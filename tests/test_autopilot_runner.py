import os
import subprocess
import tempfile
import unittest
from pathlib import Path

RUNNER = Path(__file__).resolve().parents[1] / "tools" / "autopilot.sh"


class RunnerOptionTest(unittest.TestCase):
    """The runner refuses option values and combinations the mod cannot run.

    Option checks run before the runner looks at the game, so these never touch an install.
    """

    def refused(self, *args):
        with tempfile.TemporaryDirectory() as game_dir:
            env = dict(os.environ, DARKTIDE_DIR=game_dir, DARKTIDE_LOG_DIR=game_dir)
            result = subprocess.run(
                ["bash", str(RUNNER), *args], capture_output=True, text=True, env=env, timeout=10
            )
            self.assertEqual(list(Path(game_dir).iterdir()), [], "runner wrote into the game directory")
        self.assertEqual(result.returncode, 2, result.stderr)
        return result.stderr

    def test_unknown_archetype(self):
        self.assertIn("--create-operative takes veteran", self.refused("--create-operative", "space_marine", "--stop-at", "hub"))

    def test_default_stop_at_mission(self):
        self.assertIn("needs --stop-at main_menu, hub or hub_mission", self.refused("--create-operative", "zealot"))

    def test_with_select_operative(self):
        stderr = self.refused("--create-operative", "zealot", "--stop-at", "hub", "--select-operative", "2")
        self.assertIn("drop --select-operative", stderr)

    def test_with_buy_offer_at_main_menu(self):
        stderr = self.refused("--create-operative", "zealot", "--stop-at", "main_menu", "--buy-offer", "credits")
        self.assertIn("before --buy-offer could buy there", stderr)

    def test_with_manual(self):
        self.assertIn("--manual writes no plan", self.refused("--manual", "--create-operative", "zealot"))

    def test_after_end_hub_without_mission(self):
        stderr = self.refused("--stop-at", "hub", "--after-end", "hub")
        self.assertIn("--after-end hub follows a mission", stderr)

    def test_unknown_after_end(self):
        self.assertIn("--after-end takes quit, main_menu or hub", self.refused("--after-end", "mourningstar"))

    def test_unknown_buy_offer(self):
        self.assertIn("--buy-offer takes credits or armoury", self.refused("--buy-offer", "marks"))

    def test_missions_without_hub_return(self):
        stderr = self.refused("--stop-at", "hub_mission", "--mission-end", "complete", "--missions", "2")
        self.assertIn("--missions above 1 needs --stop-at hub_mission, --after-end hub", stderr)

    def test_missions_not_a_count(self):
        self.assertIn("--missions takes a number from 1", self.refused("--missions", "0"))


if __name__ == "__main__":
    unittest.main()
