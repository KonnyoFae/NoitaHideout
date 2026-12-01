"""Check that firing and flight events stay on the projectile that produces the sound."""
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET


ASSETS = Path(__file__).resolve().parents[1] / "mods/noita_hideout/files/experimental"
BANK = "data/audio/Desktop/projectiles.bank"


class ExperimentalRocketAudio(unittest.TestCase):
    def test_native_launch_events_for_all_four_cards(self):
        missile = ET.parse(ASSETS / "missile_base.xml").getroot()
        for family in ("fission", "fusion"):
            for role in ("rocket_swarm", "missile"):
                with self.subTest(family=family, role=role):
                    leaf = ET.parse(ASSETS / f"{family}_{role}.xml").getroot()
                    components = leaf.findall("AudioComponent")
                    if role == "missile":
                        self.assertTrue(leaf.find("Base").get("file").endswith("/missile_base.xml"))
                        components += missile.findall("AudioComponent")
                    launch, = components
                    self.assertEqual(launch.get("file"), BANK)
                    event = "rocket" if role == "missile" else "bullet_rocket"
                    self.assertEqual(launch.get("event_root"), f"player_projectiles/{event}")

    def test_missile_replaces_the_rocket_motor_with_one_long_range_loop(self):
        rocket = ET.parse(ASSETS / "rocket_base.xml").getroot()
        motor, = rocket.findall("AudioLoopComponent")
        self.assertEqual(motor.get("file"), BANK)
        self.assertEqual(motor.get("event_name"), "projectiles/rocket_passby")
        self.assertEqual(motor.get("auto_play"), "1")
        missile = ET.parse(ASSETS / "missile_base.xml").getroot()
        self.assertFalse(missile.findall("AudioLoopComponent"))
        base = missile.find("Base")
        self.assertTrue(base.get("file").endswith("/rocket_base.xml"))
        override, = base.findall("AudioLoopComponent")
        self.assertEqual(override.get("event_name"), "projectiles/magic_big_passby")
