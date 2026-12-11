import tempfile
import unittest
from pathlib import Path

import engine_check


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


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


if __name__ == "__main__":
    unittest.main()
