# Game updates

BetterBots, FullSolo, Hadron's Blessing and this devkit all read the decompiled Darktide source
([Aussiemon/Darktide-Source-Code](https://github.com/Aussiemon/Darktide-Source-Code), one commit per
game version, subject `Added Version 1.14.1 12-08-26`). Each repo pins the revision it was last
checked against, and they share CI from this repo: CI on push checks the pinned revision, and an
hourly drift job checks the newest one, so a patch that breaks a repo opens an issue there before
anyone pushes to it.

| Repo | Pin | CI (pinned revision) | Drift check (newest revision) |
| --- | --- | --- | --- |
| [BetterBots](https://github.com/hummat/BetterBots) | `darktide-source.json` | `make check-ci` | `make patch-check`: hook targets, module paths, engine fields |
| [FullSolo](https://github.com/hummat/FullSolo) | `darktide-source.json` | `make check-ci` | `make engine-check`: hook targets, module paths, the reviewed backend request inventory, the game's backend clients through the router |
| [Hadron's Blessing](https://github.com/hummat/hadrons-blessing) | `data/ground-truth/source-snapshots/manifest.json` | `make check` | `make source-check`: regenerates all data from the newest revision and fails when `make check` fails or a tracked file changes; a revision that changes no data passes with the old pin |
| darktide-devkit | `darktide-source.json` | `make check-ci` | `make engine-check`: module paths and hook targets of the mods |

A pin is a JSON object with `git_revision` (the full commit hash) and `game_version`. Hadron's
Blessing's manifest has more fields (`id`, `created_at`, `localization_notes`) and is the source
snapshot its records cite.

## Shared CI

`.github/actions/darktide-source` checks the decompiled source out shallowly next to the repo, at
`../Darktide-Source-Code`, which is where every repo looks for it by default. It reads
`git_revision` from `pin-file` (default `darktide-source.json`), or takes the newest revision with
`latest: "true"`, and outputs the revision as `sha` and its commit subject as `subject`.

```yaml
- uses: hummat/darktide-devkit/.github/actions/darktide-source@main
  with:
    pin-file: data/ground-truth/source-snapshots/manifest.json # only where the pin lives elsewhere
```

`.github/workflows/darktide-check.yml` is the reusable CI of BetterBots, FullSolo and this repo.
The three share one toolchain and the same `make` targets (`format`, `format-check`, `lint`,
`lsp-check`, `type`, `test`, `check`, `check-ci`): LuaJIT, the game's Lua, with busted and luacheck
from LuaRocks, StyLua, lua-language-server, shellcheck, ripgrep and, when the repo has a
`pyproject.toml`, uv with its dev group (ruff, pyright, pytest). The workflow checks out the caller
with its pinned source next to it and runs `check` (default `make check-ci`); on pull requests a
second job checks the commit subjects against Conventional Commits. StyLua and lua-language-server
versions are pinned in the workflow; keep local installs on the same versions, since a newer StyLua
can format differently.

```yaml
jobs:
  check:
    uses: hummat/darktide-devkit/.github/workflows/darktide-check.yml@main
```

`.github/workflows/darktide-engine-drift.yml` is a reusable workflow. It checks out the caller and the
newest source, installs what `setup` names, runs `check` and keeps one open issue labelled
`engine-drift` per repo (`.github/actions/engine-drift-report`): a failing check opens it, a failing
check on a newer source comments on it with the `ERROR:` lines of the output (or its last 40 lines),
and a passing check closes it. The run fails only when it opened the issue or commented on it, so
GitHub's failed-run mail arrives once per broken source version. The label is created on first
use. Each caller looks like this, with its own minute:

```yaml
on:
  schedule:
    - cron: "53 * * * *"
  workflow_dispatch:

permissions:
  contents: read
  issues: write

concurrency:
  group: engine-drift
  cancel-in-progress: false

jobs:
  engine-drift:
    uses: hummat/darktide-devkit/.github/workflows/darktide-engine-drift.yml@main
    with:
      check: make engine-check
      reproduce: git -C ../Darktide-Source-Code pull --ff-only && make engine-check
      setup: sudo apt-get update -qq && sudo apt-get install -y -qq luajit # optional
```

The callers use `@main`, so a change pushed here reaches all four repos on their next run. GitHub
disables a scheduled workflow after 60 days without activity in its repo; re-enable it from the
repo's Actions tab.

### Your own repo

Any Darktide mod repo can call these workflows. A caller needs:

- `darktide-source.json` with `git_revision`, the full hash of the source commit it last passed
  against, and `game_version`. The check job reads it on every run.
- A `make check-ci` target, or `with: check: <command>`.
- With a `pyproject.toml`, a `dev` dependency group, since the workflow runs `uv sync --group dev`.
- Conventional Commits subjects on pull requests, or `with: commit-lint: false`.
- `issues: write` for the drift workflow.

The check job installs the whole toolchain above on `ubuntu-latest`, whether your check uses it or
not. To check your own mods' module paths and hooks, add this to your `check`; the devkit sits next
to the source checkout, where the tool looks by default:

```sh
git clone --depth 1 https://github.com/hummat/darktide-devkit.git ../darktide-devkit
python3 ../darktide-devkit/tools/engine_check.py --repo .
```

There are no release tags yet, so `@main` follows every change here; pin a commit hash instead to
take changes when you choose.

## After a patch

The drift jobs can only see a patch once the decompiled repo has published it. Until then the
Steam build and the source differ, and nothing reports it.

1. Pull the source: `git -C ~/git/Darktide-Source-Code pull --ff-only`. Hadron's Blessing needs a
   clean checkout of exactly the pinned revision; create a worktree for it and point `.source-root`
   at it (`git -C ~/git/Darktide-Source-Code worktree add --detach .worktrees/hb-pin-<version> <sha>`).
2. Run each repo's drift check locally against the new source and fix what fails. BetterBots:
   `make patch-check-refresh`, then the review in its `make patch-audit`. FullSolo: `make
   engine-check`; when the request inventory changed, review the router against the new requests.
   devkit: `make check`. Hadron's Blessing regenerates everything from the source: update the
   manifest, then `make check` (see its AGENTS.md, Source Root Contract).
3. Move each pin once its repo passes: edit `darktide-source.json` (both fields), or in FullSolo
   `python3 tools/engine_check.py --update`, which writes the inventory and the pin together.
4. Steps that need the patched game, after a first start so it caches the new item catalog:
   - `python3 tools/item_catalog.py export --out item-catalog.json` feeds Hadron's Blessing
     (`npm run item-traits:build -- item-catalog.json`) and BetterBots
     (`make profile-authoring-reference`).
   - `mods/loc_dump` at character select writes the English names Hadron's Blessing applies with
     `npm run loc:apply`.
   - FullSolo's offline start ends at a sign-in error on a new game version until an online capture
     of that version is merged with `tools/resync.py game-data` (FullSolo `docs/validation.md`).
   - BetterBots validates in a SoloPlay run (its `docs/dev/validation-tracker.md`).

Push the devkit first when its shared CI changed, since the other repos run it from `main`.
