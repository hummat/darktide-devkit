#!/usr/bin/env python3
"""Check a mod repository's Lua against a decompiled Darktide source checkout.

The repository is the devkit checkout unless --repo names another one; it must be a git checkout. Every
*.lua file git tracks in it is read: untracked and ignored Lua (worktrees, scratch, installed rocks) is not.

paths: every "scripts/..." module or directory a Lua file names exists in the source. Paths under
       scripts/mods/ are the mods' own files, which the game source lacks, and are skipped.
hooks: every Class.member a mod hooks (mod:hook, mod:hook_safe, mod:hook_origin, with the class as a
       global, a "Class" string or CLASS.Class) is assigned as Class.member = ... somewhere in the
       source. Members a class only inherits are not followed, and hooks on a lowercase local (such as
       the instance a hook_require callback gets) are not checked. Files under a tests/ directory are
       skipped here: their hooks are test fakes.

The mods' other engine reads (view, manager and extension fields) are not checked; only a run in the
game tests them. Errors print as "ERROR: ..." lines, which the engine-drift workflow copies into its issue.
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path, PurePosixPath

REPOSITORY = Path(__file__).resolve().parents[1]
MODULE_PATH = re.compile(
    r'"(scripts/[A-Za-z0-9_/]*[A-Za-z0-9_])"'
)  # A literal ending in "/" is a prefix, not a module.
HOOK = re.compile(r'\bmod:hook(?:_safe|_origin)?\(\s*(?:CLASS\.)?"?([A-Z]\w*)"?\s*,\s*"([A-Za-z_]\w*)"')


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8-sig", errors="replace")


def check(source: Path, repository: Path = REPOSITORY) -> list[str]:
    """The errors of the Lua files in repository against the source checkout; empty when they match."""
    if not (source / "scripts").is_dir():
        return [f"no decompiled source at {source} (clone https://github.com/Aussiemon/Darktide-Source-Code)"]
    modules = {
        path.relative_to(source).with_suffix("").as_posix(): path for path in (source / "scripts").rglob("*.lua")
    }
    directories = {parent.as_posix() for module in modules for parent in PurePosixPath(module).parents}
    listing = subprocess.run(
        ["git", "-C", str(repository), "ls-files", "-z", "--", "*.lua"], capture_output=True, text=True
    )
    if listing.returncode != 0:
        return [f"cannot list the tracked Lua files of {repository}: {listing.stderr.strip()}"]
    errors, hooks = [], set()
    for name in sorted(listing.stdout.split("\0")[:-1]):  # Each name ends in NUL.
        path = repository / name
        if not path.is_file():  # Tracked but deleted in the worktree.
            continue
        relative = Path(name)
        text = read(path)
        errors.extend(
            f"{name}: module {module} not found"
            for module in sorted(set(MODULE_PATH.findall(text)))
            if module not in modules and module not in directories and not module.startswith("scripts/mods/")
        )
        if "tests" not in relative.parts[:-1]:
            hooks.update((name, owner, member) for owner, member in HOOK.findall(text))
    if not hooks and repository == REPOSITORY:  # The devkit's mods hook; another repository may not.
        errors.append(f"no hooks found in {repository}; the hook pattern no longer matches the mods")
    texts = [read(path) for path in modules.values()]
    for name, owner, member in sorted(hooks):
        assignment = re.compile(rf"^{owner}\.{member}\s*=[^=]", re.M)
        if not any(assignment.search(text) for text in texts):
            errors.append(f"{name}: hooked {owner}.{member} is not assigned in the source")
    return errors


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="Check a mod repository's Lua against the decompiled source.")
    parser.add_argument(
        "--source",
        type=Path,
        default=REPOSITORY.parent / "Darktide-Source-Code",
        help="decompiled source checkout (default: ../Darktide-Source-Code)",
    )
    parser.add_argument(
        "--repo",
        type=Path,
        default=REPOSITORY,
        help="mod repository whose Lua is checked (default: this devkit checkout)",
    )
    args = parser.parse_args(argv)
    source = args.source.resolve()
    errors = check(source, args.repo.resolve())
    for error in errors:
        print("ERROR: " + error)
    if errors:
        return 1
    head = subprocess.run(["git", "-C", str(source), "rev-parse", "--short=8", "HEAD"], capture_output=True, text=True)
    print(f"engine check: module paths and hooks match the source at {head.stdout.strip() or 'unknown'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
