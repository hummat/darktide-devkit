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
            result = subprocess.run(["bash", str(RUNNER), *args], capture_output=True, text=True, env=env, timeout=10)
            self.assertEqual(list(Path(game_dir).iterdir()), [], "runner wrote into the game directory")
        self.assertEqual(result.returncode, 2, result.stderr)
        return result.stderr

    def test_unknown_archetype(self):
        self.assertIn(
            "--create-operative takes veteran", self.refused("--create-operative", "space_marine", "--stop-at", "hub")
        )

    def test_default_stop_at_mission(self):
        self.assertIn("needs --stop-at main_menu, hub or hub_mission", self.refused("--create-operative", "zealot"))

    def test_with_select_archetype(self):
        stderr = self.refused("--create-operative", "zealot", "--stop-at", "hub", "--select-archetype", "veteran:2")
        self.assertIn("drop --select-archetype", stderr)

    def test_with_buy_offer_at_main_menu(self):
        stderr = self.refused("--create-operative", "zealot", "--stop-at", "main_menu", "--buy-offer", "credits")
        self.assertIn("before --buy-offer could buy there", stderr)

    def test_with_manual(self):
        for args in (
            ("--create-operative", "zealot"),
            ("--board-map", "km_enforcer_twins"),
            ("--horde-first-wave",),
            ("--import-choices", "import,keep"),
        ):
            with self.subTest(args=args):
                self.assertIn("--manual writes no plan", self.refused("--manual", *args))

    def test_import_choice_list(self):
        for args in ((), ("",), ("import,keep,",), ("import,,keep",), ("import,skip",)):
            with self.subTest(args=args):
                stderr = self.refused("--stop-at", "main_menu", "--import-choices", *args)
                self.assertIn("--import-choices takes a comma-separated list", stderr)

    def test_import_choices_need_main_menu(self):
        self.assertIn("--import-choices needs --stop-at main_menu", self.refused("--import-choices", "keep"))

    def test_import_choices_exclude_main_menu_actions(self):
        for flag, value in (
            ("--create-operative", "zealot"),
            ("--buy-offer", "credits"),
            ("--select-archetype", "veteran"),
        ):
            with self.subTest(flag=flag):
                stderr = self.refused("--stop-at", "main_menu", "--import-choices", "import,keep", flag, value)
                self.assertIn(f"--import-choices excludes {flag}", stderr)

    def test_after_end_hub_without_mission(self):
        stderr = self.refused("--stop-at", "hub", "--after-end", "hub")
        self.assertIn("--after-end hub follows a mission", stderr)

    def test_unknown_after_end(self):
        self.assertIn("--after-end takes quit, main_menu or hub", self.refused("--after-end", "mourningstar"))

    def test_unknown_buy_offer(self):
        self.assertIn("--buy-offer takes credits, armoury or marks", self.refused("--buy-offer", "plasteel"))

    def test_equip_bought_without_buy_offer(self):
        self.assertIn("--equip-bought needs --buy-offer", self.refused("--equip-bought"))

    def test_missions_without_hub_return(self):
        stderr = self.refused("--stop-at", "hub_mission", "--mission-end", "complete", "--missions", "2")
        self.assertIn("--missions above 1 needs --stop-at hub_mission, --after-end hub", stderr)

    def test_missions_with_lose(self):
        stderr = self.refused(
            "--stop-at", "hub_mission", "--after-end", "hub", "--mission-end", "lose", "--missions", "2"
        )
        self.assertIn("--missions above 1 needs --mission-end complete or run_through; a lost mission ends", stderr)

    def test_expedition_loot(self):
        for args, message in (
            (
                ("--mission-end", "complete"),
                "--expedition-loot needs --expedition-mission or --soloplay-mode expedition",
            ),
            (("--soloplay-mode", "expedition"), "--expedition-loot needs --mission-end complete"),
        ):
            with self.subTest(args=args):
                self.assertIn(message, self.refused("--expedition-loot", *args))

    def test_missions_not_a_count(self):
        self.assertIn("--missions takes a number from 1", self.refused("--missions", "0"))

    def test_select_archetype_not_a_choice(self):
        for value in ("2", "space_marine", "veteran:0", "veteran:"):
            with self.subTest(value=value):
                self.assertIn(
                    "--select-archetype takes ARCHETYPE or ARCHETYPE:K", self.refused("--select-archetype", value)
                )

    def test_unknown_craft_op(self):
        stderr = self.refused("--stop-at", "hub", "--buy-offer", "credits", "--craft", "upgrade_rarity,reroll_perk")
        self.assertIn("--craft takes a comma-separated list", stderr)

    def test_craft_without_buy_offer(self):
        self.assertIn("--craft needs --buy-offer", self.refused("--stop-at", "hub", "--craft", "upgrade_rarity"))

    def test_craft_outside_the_hub(self):
        stderr = self.refused("--buy-offer", "credits", "--craft", "upgrade_rarity")
        self.assertIn("--craft needs --stop-at hub or hub_mission", stderr)

    def test_craft_after_sacrifice(self):
        stderr = self.refused("--stop-at", "hub", "--buy-offer", "credits", "--craft", "sacrifice,upgrade_rarity")
        self.assertIn("--craft sacrifice must be the last operation", stderr)

    def test_sacrifice_with_equip_bought(self):
        stderr = self.refused("--stop-at", "hub", "--buy-offer", "credits", "--equip-bought", "--craft", "sacrifice")
        self.assertIn("--craft sacrifice destroys the item --equip-bought equips", stderr)

    def test_buy_kind_not_a_kind(self):
        stderr = self.refused("--buy-offer", "credits", "--buy-kind", "curio")
        self.assertIn("--buy-kind takes weapon or gadget", stderr)

    def test_buy_kind_without_buy_offer(self):
        self.assertIn("--buy-kind needs --buy-offer", self.refused("--buy-kind", "gadget"))

    def test_gadget_from_the_armoury(self):
        stderr = self.refused("--buy-offer", "armoury", "--buy-kind", "gadget")
        self.assertIn("--buy-kind gadget needs --buy-offer credits or marks", stderr)

    def test_contracts_outside_the_hub(self):
        self.assertIn("--contracts needs --stop-at hub or hub_mission", self.refused("--contracts"))

    def test_buy_blessing_outside_the_hub(self):
        self.assertIn("--buy-blessing needs --stop-at hub or hub_mission", self.refused("--buy-blessing"))

    def test_talents_outside_the_hub(self):
        self.assertIn("--talents needs --stop-at hub or hub_mission", self.refused("--talents"))

    def test_claim_penances_outside_the_hub(self):
        self.assertIn("--claim-penances needs --stop-at hub or hub_mission", self.refused("--claim-penances"))

    def test_contract_reroll_without_contracts(self):
        stderr = self.refused("--stop-at", "hub", "--contract-reroll", "1")
        self.assertIn("--contract-reroll needs --contracts", stderr)

    def test_contract_reroll_not_a_count(self):
        stderr = self.refused("--stop-at", "hub", "--contracts", "--contract-reroll", "0")
        self.assertIn("--contract-reroll takes a number from 1", stderr)

    def test_board_circumstance_without_board_mission(self):
        stderr = self.refused("--stop-at", "hub_mission", "--board-circumstance")
        self.assertIn("--board-circumstance needs --board-mission", stderr)

    def test_board_page_and_category(self):
        for args, message in (
            (("--board-page", "heresy"), "--board-page needs --board-mission"),
            (("--board-mission", "--board-page", "tier5"), "--board-page takes uprising"),
            (("--board-category", "maelstrom"), "--board-category needs --board-mission"),
            (("--board-mission", "--board-category", "event"), "--board-category takes common or maelstrom"),
        ):
            with self.subTest(args=args):
                self.assertIn(message, self.refused("--stop-at", "hub_mission", *args))

    def test_run_through_extras_without_run_through(self):
        for flag in ("--kill-enemies", "--side-pickups"):
            with self.subTest(flag=flag):
                self.assertIn(
                    flag + " needs --mission-end run_through", self.refused("--mission-end", "complete", flag)
                )

    def test_unknown_soloplay_mode(self):
        self.assertIn("--soloplay-mode takes normal or expedition", self.refused("--soloplay-mode", "mortis"))

    def test_expedition_with_board_mission(self):
        stderr = self.refused("--stop-at", "hub_mission", "--soloplay-mode", "expedition", "--board-mission")
        self.assertIn("--soloplay-mode expedition starts through SoloPlay", stderr)

    def test_expedition_without_mission(self):
        stderr = self.refused("--stop-at", "hub", "--soloplay-mode", "expedition")
        self.assertIn("--soloplay-mode expedition needs --stop-at mission or hub_mission", stderr)

    def test_expedition_run_through(self):
        stderr = self.refused("--soloplay-mode", "expedition", "--mission-end", "run_through")
        self.assertIn("--soloplay-mode expedition needs --mission-end quit or complete", stderr)

    def test_hub_terminal_starts(self):
        for args, message in (
            (("--horde-mission",), "--horde-mission needs --stop-at hub_mission"),
            (("--stop-at", "hub", "--expedition-mission"), "--expedition-mission needs --stop-at hub_mission"),
            (
                ("--stop-at", "hub_mission", "--board-mission", "--horde-mission"),
                "--board-mission and --horde-mission exclude each other",
            ),
            (
                ("--stop-at", "hub_mission", "--horde-mission", "--expedition-mission"),
                "--horde-mission and --expedition-mission exclude each other",
            ),
            (
                ("--stop-at", "hub_mission", "--horde-mission", "--mission-end", "run_through"),
                "--horde-mission needs --mission-end quit or complete",
            ),
            (
                ("--stop-at", "hub_mission", "--expedition-mission", "--mission-end", "run_through"),
                "--expedition-mission needs --mission-end quit or complete",
            ),
            (
                ("--stop-at", "hub_mission", "--soloplay-mode", "expedition", "--expedition-mission"),
                "--soloplay-mode expedition starts through SoloPlay; drop --expedition-mission",
            ),
        ):
            with self.subTest(args=args):
                self.assertIn(message, self.refused(*args))

    def test_opening_requires_a_havoc_or_expedition_terminal_start_and_quit(self):
        for args, message in (
            ((), "--mission-end opening needs --havoc-mission or --expedition-mission"),
            (
                ("--stop-at", "hub_mission", "--havoc-mission", "--after-end", "hub"),
                "--mission-end opening needs --after-end quit",
            ),
        ):
            with self.subTest(args=args):
                self.assertIn(message, self.refused("--mission-end", "opening", *args))

    def test_horde_first_wave(self):
        self.assertIn("--horde-first-wave needs --horde-mission", self.refused("--horde-first-wave"))
        for mission_end in ("complete", "run_through"):
            with self.subTest(mission_end=mission_end):
                stderr = self.refused(
                    "--stop-at", "hub_mission", "--horde-mission", "--horde-first-wave", "--mission-end", mission_end
                )
                self.assertIn("--horde-first-wave needs --mission-end quit", stderr)

    def test_horde_waves(self):
        horde = ("--stop-at", "hub_mission", "--horde-mission")
        for args, message in (
            (("--stop-at", "hub_mission", "--horde-waves", "3"), "--horde-waves needs --horde-mission"),
            ((*horde, "--horde-waves", "3", "--mission-end", "complete"), "--horde-waves needs --mission-end quit"),
            ((*horde, "--horde-waves", "3", "--horde-first-wave"), "--horde-waves and --horde-first-wave exclude"),
            ((*horde, "--horde-waves", "0"), "--horde-waves takes a number from 1 to 12"),
            ((*horde, "--horde-waves", "13"), "--horde-waves takes a number from 1 to 12"),
            ((*horde, "--horde-waves", "three"), "--horde-waves takes a number from 1 to 12"),
        ):
            with self.subTest(args=args):
                self.assertIn(message, self.refused(*args))

    def test_board_campaign(self):
        for args, message in (
            (("--board-campaign", "spillway"), "--board-campaign needs --board-mission"),
            (("--board-mission", "--board-campaign", "tertium"), "--board-campaign takes player-journey"),
            (
                ("--board-mission", "--board-campaign", "spillway", "--board-category", "maelstrom"),
                "--board-campaign picks a story mission",
            ),
            (
                ("--board-mission", "--board-campaign", "spillway", "--board-circumstance"),
                "--board-campaign picks a story mission",
            ),
        ):
            with self.subTest(args=args):
                self.assertIn(message, self.refused("--stop-at", "hub_mission", *args))

    def test_board_map(self):
        board = ("--stop-at", "hub_mission", "--board-mission")
        stderr = self.refused(*board, "--board-map", "km_enforcer_twins")
        self.assertIn("--board-map needs --board-campaign", stderr)
        for args in ((), ("",), ("Orthus Offensive",)):
            with self.subTest(args=args):
                stderr = self.refused(*board, "--board-campaign", "player-journey", "--board-map", *args)
                self.assertIn("--board-map takes a map ID", stderr)

    def test_hub_checks_outside_the_hub(self):
        for flag in ("--havoc-reward", "--exchange-offers"):
            with self.subTest(flag=flag):
                self.assertIn(flag + " needs --stop-at hub or hub_mission", self.refused(flag))


class PlanTest(unittest.TestCase):
    """The runner writes each plan option as the mod's plan key.

    A stub `steam` copies the plan file and writes a console log whose autopilot quits; a stub `pgrep`
    reports no game. Nothing touches a real install.
    """

    def plan(self, *args):
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            game = root / "game"
            (game / "mods").mkdir(parents=True)
            (game / "mods" / "mod_load_order.txt").write_text("autopilot\n")
            (game / "binaries").mkdir()
            (game / "bundle").mkdir()
            (game / "bundle" / "bundle_database.data").write_bytes(b"\x009ba626afa44a3aa3.patch_999\x00")
            (root / "logs").mkdir()
            stubs = root / "bin"
            stubs.mkdir()
            (stubs / "steam").write_text(
                f'#!/bin/sh\ncp "{game}/binaries/devkit_autopilot.txt" "{root}/plan.txt"\n'
                f"printf '[MOD][autopilot][ECHO] autopilot: quitting (hub checks done)\\n[Log end]\\n'"
                f' >"{root}/logs/console-1.log"\n'
            )
            (stubs / "pgrep").write_text("#!/bin/sh\nexit 1\n")
            for stub in stubs.iterdir():
                stub.chmod(0o755)
            env = dict(
                os.environ,
                DARKTIDE_DIR=str(game),
                DARKTIDE_LOG_DIR=str(root / "logs"),
                PATH=f"{stubs}:{os.environ['PATH']}",
            )
            result = subprocess.run(["bash", str(RUNNER), *args], capture_output=True, text=True, env=env, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            return (root / "plan.txt").read_text().splitlines()

    def test_hub_terminal_and_check_keys(self):
        lines = self.plan(
            "--stop-at",
            "hub_mission",
            "--mission-end",
            "complete",
            "--board-mission",
            "--board-campaign",
            "player-journey",
            "--board-map",
            "km_enforcer_twins",
            "--havoc-reward",
            "--exchange-offers",
        )
        for line in (
            "board_mission=true",
            "board_campaign=player-journey",
            "board_map=km_enforcer_twins",
            "horde_mission=false",
            "horde_first_wave=false",
            "expedition_mission=false",
            "havoc_reward=true",
            "exchange_offers=true",
        ):
            with self.subTest(line=line):
                self.assertIn(line, lines)
        for flag, line in (
            ("--horde-mission", "horde_mission=true"),
            ("--expedition-mission", "expedition_mission=true"),
        ):
            with self.subTest(flag=flag):
                self.assertIn(line, self.plan("--stop-at", "hub_mission", "--mission-end", "complete", flag))

    def test_mission_end_lose_key(self):
        self.assertIn("mission_end=lose", self.plan("--mission-end", "lose", "--after-end", "main_menu"))

    def test_expedition_loot_key(self):
        lines = self.plan("--soloplay-mode", "expedition", "--mission-end", "complete", "--expedition-loot")
        self.assertIn("expedition_loot=true", lines)

    def test_horde_first_wave_key(self):
        lines = self.plan("--stop-at", "hub_mission", "--horde-mission", "--horde-first-wave")
        self.assertIn("horde_first_wave=true", lines)

    def test_horde_waves_key(self):
        lines = self.plan("--stop-at", "hub_mission", "--horde-mission", "--horde-waves", "3")
        self.assertIn("horde_waves=3", lines)
        self.assertNotIn("horde_waves=", "\n".join(self.plan("--stop-at", "hub_mission", "--horde-mission")))

    def test_import_choices_key(self):
        lines = self.plan("--stop-at", "main_menu", "--import-choices", "import,keep")
        self.assertIn("import_choices=import,keep", lines)


class LogEndTest(unittest.TestCase):
    """A manual session passes only when the console log's last line is the engine's [Log end] and
    the log holds no engine crash.

    A stub `steam` writes the console log and a stub `pgrep` reports no game, or one that runs until
    the runner's `pkill`; nothing touches a real install.
    """

    def manual_run(self, log_text, game_until_killed=False, patched=True):
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            (root / "game" / "mods").mkdir(parents=True)
            (root / "game" / "mods" / "mod_load_order.txt").write_text("dmf\n")
            # The bundle database as dtkit-patch leaves it names DML's boot bundle patch.
            (root / "game" / "bundle").mkdir()
            (root / "game" / "bundle" / "bundle_database.data").write_bytes(
                b"\x00\x01" + (b"9ba626afa44a3aa3.patch_999" if patched else b"9ba626afa44a3aa3.stream") + b"\x00"
            )
            (root / "logs").mkdir()
            (root / "log.txt").write_bytes(log_text.encode())
            stubs = root / "bin"
            stubs.mkdir()
            (stubs / "steam").write_text(f'#!/bin/sh\ncp "{root}/log.txt" "{root}/logs/console-1.log"\n')
            # With game_until_killed, a game process runs from the launch until the runner's pkill.
            running = (
                f'[ -e "{root}/logs/console-1.log" ] && [ ! -e "{root}/killed" ] && echo 4242 && exit 0\n'
                if game_until_killed
                else ""
            ) + "exit 1\n"
            (stubs / "pgrep").write_text("#!/bin/sh\n" + running)
            (stubs / "pkill").write_text(f'#!/bin/sh\ntouch "{root}/killed"\n')
            for stub in stubs.iterdir():
                stub.chmod(0o755)
            env = dict(
                os.environ,
                DARKTIDE_DIR=str(root / "game"),
                DARKTIDE_LOG_DIR=str(root / "logs"),
                PATH=f"{stubs}:{os.environ['PATH']}",
            )
            return subprocess.run(
                ["bash", str(RUNNER), "--manual"], capture_output=True, text=True, env=env, timeout=30
            )

    def test_log_end_inside_a_dump_is_not_the_end(self):
        result = self.manual_run(
            "00:35:43.834 [Application] Lua signals application exit.\n"
            "promise dump {\n[Log end]\n}\n"
            "[D3D12_RESOURCE] Render Target '#ID[1]' was not released\n"
        )
        self.assertIn("[Log end] MISSING", result.stdout)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)

    def test_log_end_last_line_with_crlf(self):
        result = self.manual_run("00:35:43.834 [Application] Lua signals application exit.\r\n[Log end]\r\n\r\n")
        self.assertIn("[Log end] present", result.stdout)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_crash_kills_the_game_at_its_reporter_and_fails(self):
        # The end of FullSolo's run 22j: an engine crash block, then [Log end], and the game kept running.
        result = self.manual_run(
            "11:17:23.002 <<Crash>>Access violation (0xc0000005) in build 1\n<</Crash>>\n"
            "<<Error Context>>\nunload package\t#ID[1]\n<</Error Context>>\n[Log end]\n",
            game_until_killed=True,
        )
        self.assertIn("game crashed and still runs at its crash reporter; killed it", result.stdout)
        self.assertEqual(result.returncode, 1, "a crashed session passed: " + result.stdout + result.stderr)

    def test_unpatched_bundle_database_is_refused_before_launch(self):
        # Run 32a: the 1.14.2 update replaced the database and the game sat at its title screen without mods.
        result = self.manual_run("[Log end]\n", patched=False)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("does not load mods (a game update replaces it)", result.stderr)
        self.assertNotIn("Launching Darktide", result.stdout, "the runner launched the game")


if __name__ == "__main__":
    unittest.main()
