"""Check the shared particle-only flight visual and impact cleanup of Hideout bolts."""
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
BOLTS = ROOT / "mods/noita_hideout/files/experimental"
BASE = BOLTS / "bolt_base.xml"


def bolt_layers(path):
    """Return this entity and its local parents if it inherits the straight-bolt base."""
    layers = []
    visited = set()
    while True:
        if path in visited:
            raise ValueError(f"Circular entity inheritance at {path}")
        visited.add(path)
        entity = ET.parse(path).getroot()
        layers.append(entity)
        if path == BASE:
            return layers
        parent = entity.find("Base")
        if parent is None or not parent.get("file", "").startswith("mods/noita_hideout/"):
            return []
        path = ROOT / parent.attrib["file"]


def effective_components(layers, kind):
    """Apply component overrides in their order within Base, then add local components."""
    result = []
    for layer in reversed(layers):
        for index, override in enumerate(layer.findall("Base/" + kind)):
            result[index].update(override.attrib)
        result.extend(dict(component.attrib) for component in layer.findall(kind))
    return result


class ExperimentalBoltVisuals(unittest.TestCase):
    def test_flight_sprites_require_an_explicit_exception_on_the_bolt(self):
        for path in BOLTS.rglob("*.xml"):
            with self.subTest(entity=path.name):
                layers = bolt_layers(path)
                if not layers:
                    continue
                has_sprite = any(
                    layer.find(".//" + kind) is not None
                    for layer in layers for kind in ("SpriteComponent", "SpriteParticleEmitterComponent")
                )
                if has_sprite:
                    self.assertIn("nh_explicit_flight_sprite", layers[0].get("tags", "").split(","))

    def test_bolts_vanish_on_collision_and_only_emit_cosmetic_particles(self):
        for name in ("fission_bolt", "fusion_bolt", "fission_sniper", "fusion_sniper"):
            with self.subTest(bolt=name):
                layers = bolt_layers(BOLTS / (name + ".xml"))
                self.assertTrue(layers)
                for layer in layers:
                    self.assertIsNone(layer.find(".//SpriteComponent"))
                    self.assertIsNone(layer.find(".//SpriteParticleEmitterComponent"))
                attributes, = effective_components(layers, "ProjectileComponent")
                self.assertEqual(attributes["on_death_gfx_leave_sprite"], "0")
                self.assertEqual(attributes["on_collision_die"], "1")
                self.assertEqual(attributes["collide_with_world"], "1")
                emitters = effective_components(layers, "ParticleEmitterComponent")
                self.assertTrue(emitters)
                for emitter in emitters:
                    self.assertEqual(emitter.get("emit_cosmetic_particles"), "1")
                    self.assertEqual(emitter.get("create_real_particles"), "0")
                    self.assertEqual(emitter.get("emit_real_particles", "0"), "0")

    def test_sniper_tracers_stay_compact_at_their_native_flight_speed(self):
        for name in ("fission_sniper", "fusion_sniper"):
            with self.subTest(bolt=name):
                layers = bolt_layers(BOLTS / (name + ".xml"))
                projectile, = effective_components(layers, "ProjectileComponent")
                self.assertGreater(float(projectile["speed_min"]), 1000)
                emitters = {e["_tags"]: e for e in effective_components(layers, "ParticleEmitterComponent")}
                head, trail = emitters["nh_bolt_head"], emitters["nh_bolt_trail"]
                self.assertLess(float(head["lifetime_max"]), float(trail["lifetime_min"]))
                self.assertLess(float(projectile["speed_max"]) * float(trail["lifetime_max"]), 100)
                self.assertGreater(float(head["custom_alpha"]), float(trail["custom_alpha"]))

    def test_starter_bolts_show_a_dense_coloured_head_and_a_longer_fading_trail(self):
        for name, material in (("fission_bolt", "spark_teal"), ("fusion_bolt", "spark_yellow")):
            with self.subTest(bolt=name):
                layers = bolt_layers(BOLTS / (name + ".xml"))
                emitters = effective_components(layers, "ParticleEmitterComponent")
                self.assertEqual(len(emitters), 2)
                by_role = {emitter["_tags"]: emitter for emitter in emitters}
                head, trail = by_role["nh_bolt_head"], by_role["nh_bolt_trail"]
                self.assertEqual(head["fade_based_on_lifetime"], "0")
                self.assertEqual(trail["fade_based_on_lifetime"], "1")
                self.assertLess(float(head["lifetime_max"]), float(trail["lifetime_min"]))
                self.assertGreaterEqual(float(trail["lifetime_min"]), 0.08)
                self.assertLess(float(head["trail_gap"]), float(trail["trail_gap"]))
                self.assertLessEqual(float(trail["trail_gap"]), 1.5)
                tones = []
                for emitter in (head, trail):
                    self.assertEqual(emitter["is_trail"], "1")
                    self.assertGreater(float(emitter["trail_gap"]), 0)
                    self.assertEqual(emitter["emitted_material_name"], material)
                    self.assertEqual(emitter["render_ultrabright"], "1")
                    self.assertGreaterEqual(float(emitter["custom_alpha"]), 0.9)
                    # The entity XML uses AARRGGBB. Lua reads the packed value as AABBGGRR.
                    tint = int(emitter["color"], 16)
                    red, green, blue = ((tint >> shift) & 255 for shift in (16, 8, 0))
                    if material == "spark_teal":
                        self.assertTrue(green >= blue > red, "Fission particles must stay blue-green")
                    else:
                        self.assertTrue(red > green > blue, "Fusion particles must stay amber")
                    brightest = max(red, green, blue)
                    self.assertGreaterEqual(brightest, 200)
                    self.assertGreaterEqual(brightest - min(red, green, blue), 128)
                    tones.append(red + green + blue)
                self.assertGreater(tones[0], tones[1], "The head should keep the brighter family tint")


if __name__ == "__main__":
    unittest.main()
