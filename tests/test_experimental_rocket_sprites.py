"""The four in-flight sprites reuse the original flight frames and change only the red paint."""
import hashlib
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "mods/noita_hideout/files/experimental"


class ExperimentalRocketSprites(unittest.TestCase):
    def test_exhaust_trails_are_emitted_on_the_projectile_at_the_nozzle(self):
        # In game, a child emitter samples the previous transform and leaves the exhaust behind.
        for family in ("fission", "fusion"):
            exhaust = ASSETS / f"{family}_exhaust.xml"
            for role in ("rocket_swarm", "missile"):
                with self.subTest(family=family, role=role):
                    entity = ET.parse(ASSETS / f"{family}_{role}.xml").getroot()
                    self.assertIn(exhaust, [ROOT / base.attrib["file"] for base in entity.findall("Base")])
                    self.assertNotIn(exhaust, [ROOT / base.attrib["file"] for base in entity.findall("Entity/Base")])
        exhaust = ET.parse(ASSETS / "fission_exhaust.xml").getroot()
        emitters = exhaust.findall("ParticleEmitterComponent")
        self.assertEqual(len(emitters), 2)
        for emitter in emitters:
            self.assertEqual(emitter.get("offset.x"), "-2")
            self.assertEqual(emitter.get("emit_cosmetic_particles"), "1")
            self.assertEqual(emitter.get("create_real_particles"), "0")
        fusion_parent = ET.parse(ASSETS / "fusion_exhaust.xml").getroot().find("Base")
        self.assertEqual(ROOT / fusion_parent.attrib["file"], ASSETS / "fission_exhaust.xml")

    def test_recolours_preserve_the_vanilla_sheets_and_animation_origins(self):
        # SHA-256 of each original RGBA pixel buffer in data/projectiles_gfx.
        sources = {
            "rocket_swarm": ((36, 6), ("4.5", "3"), ("12", "6", "0", "0.09"),
                            "359efdf0f297eac599ce934b7e98c7ab8986c68f97c39fd44daeaa968c057735"),
            "missile": ((38, 9), ("3", "4.5"), ("13", "9", "1", "0.1"),
                        "b904021193762830e2bb44d0fc68208b7b11aae48df5cfe4df30f7e1c72427df"),
        }
        for family, paints in {
            "fission": ((17, 205, 169), (119, 255, 225)),
            "fusion": ((244, 127, 26), (255, 207, 83)),
        }.items():
            original_paint = dict(zip(paints, ((207, 51, 51), (216, 93, 93))))
            for role, (size, origin, sequence, digest) in sources.items():
                with self.subTest(family=family, role=role):
                    stem = f"{family}_{role}_sprite"
                    sprite = ET.parse(ASSETS / (stem + ".xml")).getroot()
                    self.assertEqual((sprite.get("offset_x"), sprite.get("offset_y")), origin)
                    animation = sprite.find("RectAnimation")
                    self.assertEqual(animation.get("name"), sprite.get("default_animation"))
                    self.assertEqual(animation.get("frame_count"), "3")
                    self.assertEqual(animation.get("frames_per_row"), "3")
                    self.assertEqual(animation.get("pos_x"), "0")
                    self.assertEqual(tuple(animation.get(k) for k in
                                     ("frame_width", "frame_height", "pos_y", "frame_wait")), sequence)
                    self.assertEqual(animation.get("shrink_by_one_pixel", "0"), "1" if role == "missile" else "0")
                    png = ROOT / sprite.attrib["filename"]
                    self.assertEqual(png, ASSETS / (stem + ".png"))
                    with Image.open(png) as sheet:
                        self.assertEqual(sheet.size, size)
                        pixels = sheet.convert("RGBA")
                    colours = {colour for count, colour in pixels.getcolors()}
                    for colour in paints:
                        self.assertIn((*colour, 255), colours)
                    for y in range(pixels.height):
                        for x in range(pixels.width):
                            r, g, b, a = pixels.getpixel((x, y))
                            if a and (r, g, b) in original_paint:
                                pixels.putpixel((x, y), (*original_paint[(r, g, b)], a))
                    self.assertEqual(hashlib.sha256(pixels.tobytes()).hexdigest(), digest)
