import contextlib
import io
import subprocess
import tempfile
import unittest
from pathlib import Path

import engine_check


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def track(repository: Path) -> None:
    """Make repository a git checkout that tracks every file in it so far."""
    subprocess.run(["git", "init", "-q", str(repository)], check=True)
    subprocess.run(["git", "-C", str(repository), "add", "-A"], check=True)


class EngineCheckTest(unittest.TestCase):
    def test_reports_missing_modules_and_hook_targets_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, repository = Path(tmp) / "source", Path(tmp) / "repo"
            write(source / "scripts/systems/objective_system.lua", "ObjectiveSystem.start = function (self)\nend\n")
            write(
                repository / "mods/a/scripts/mods/a/a.lua",
                'local PATH = "scripts/systems/objective_system"\n'
                'local gone = require("scripts/systems/removed_system")\n'
                'local prefix = "scripts/settings/"\n'
                'mod:hook(ObjectiveSystem, "start", function(func, self) end)\n'
                'mod:hook_safe(ObjectiveSystem, "finish", function(self) end)\n',
            )
            write(
                repository / "tests/a.lua",
                'package.preload["scripts/utilities/gone"] = nil\nmod:hook(Fake, "member", nil)\n',
            )
            track(repository)

            errors = engine_check.check(source, repository)

        # A prefix literal, an existing module and a hook on an assigned member pass; a hook in a test is
        # the test's fake, not a mod hook.
        self.assertEqual(
            errors,
            [
                "mods/a/scripts/mods/a/a.lua: module scripts/systems/removed_system not found",
                "tests/a.lua: module scripts/utilities/gone not found",
                "mods/a/scripts/mods/a/a.lua: hooked ObjectiveSystem.finish is not assigned in the source",
            ],
        )

    def test_repo_option_checks_another_repository_layout(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "source"
            write(source / "scripts/systems/objective_system.lua", "ObjectiveSystem.start = function (self)\nend\n")
            outcomes = {}
            for member in ("start", "finish"):
                repository = Path(tmp) / member
                write(
                    repository / "scripts/mods/X/x.lua",
                    f'mod:hook_safe(ObjectiveSystem, "{member}", function(self) end)\n',
                )
                track(repository)
                # Untracked Lua is not the repository's own.
                write(repository / "scratch/x.lua", 'mod:hook(Gone, "member", nil)\n')
                stdout = io.StringIO()
                with contextlib.redirect_stdout(stdout):
                    status = engine_check.main(["--source", str(source), "--repo", str(repository)])
                outcomes[member] = (status, stdout.getvalue())

        self.assertEqual(outcomes["start"][0], 0)
        self.assertEqual(outcomes["finish"][0], 1)
        self.assertEqual(
            outcomes["finish"][1],
            "ERROR: scripts/mods/X/x.lua: hooked ObjectiveSystem.finish is not assigned in the source\n",
        )

    def test_other_repositories_follow_dmf_conventions(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "source"
            write(source / "scripts/systems/objective_system.lua", "ObjectiveSystem.start = function (self)\nend\n")
            hooking, plain = Path(tmp) / "hooking", Path(tmp) / "plain"
            write(
                hooking / "scripts/mods/X/x.lua",
                'local helper = mod:io_dofile("X/scripts/mods/X/helper")\n'
                'local own = require("scripts/mods/X/helper")\n'
                'local contexts = { "scripts/systems" }\n'
                'mod:hook_safe("ObjectiveSystem", "start", function(self) end)\n'
                'mod:hook_safe("ObjectiveSystem", "finish", function(self) end)\n'
                'mod:hook(CLASS.ObjectiveSystem, "update", function(func, self) end)\n'
                'mod:hook_require("scripts/systems/objective_system", function(instance)\n'
                '    mod:hook(instance, "anything", function(func, self) end)\n'
                "end)\n",
            )
            write(plain / "scripts/mods/Y/y.lua", 'local O = require("scripts/systems/objective_system")\n')
            track(hooking)
            track(plain)

            hooking_errors = engine_check.check(source, hooking)
            plain_errors = engine_check.check(source, plain)

        # String and CLASS owners are checked; a source directory, the mod's own scripts/mods/ path and a hook
        # on a local are not errors.
        self.assertEqual(
            hooking_errors,
            [
                "scripts/mods/X/x.lua: hooked ObjectiveSystem.finish is not assigned in the source",
                "scripts/mods/X/x.lua: hooked ObjectiveSystem.update is not assigned in the source",
            ],
        )
        self.assertEqual(plain_errors, [], "a mod repository without hooks is not an error")

    def test_repository_must_be_a_git_checkout(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, repository = Path(tmp) / "source", Path(tmp) / "repo"
            write(source / "scripts/systems/objective_system.lua", "ObjectiveSystem.start = function (self)\nend\n")
            write(repository / "scripts/mods/X/x.lua", 'mod:hook(ObjectiveSystem, "start", nil)\n')

            errors = engine_check.check(source, repository)

        self.assertEqual(len(errors), 1)
        self.assertTrue(errors[0].startswith(f"cannot list the tracked Lua files of {repository}: "))


if __name__ == "__main__":
    unittest.main()
