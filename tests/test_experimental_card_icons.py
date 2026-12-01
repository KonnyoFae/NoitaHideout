"""Check experimental card silhouettes and their family markers against vanilla artwork."""
from pathlib import Path
import unittest
from PIL import Image


ICONS = Path(__file__).resolve().parents[1] / "mods/noita_hideout/files/experimental"
# Opaque pixels of LIGHT_BULLET_TRIGGER and BULLET_TRIGGER below the marker.
# Both vanilla cards move the projectile down by three pixels to make room.
BODIES = {
    "fission": (".......#....#...", ".....#..##.###..", "..#..###.####.#.",
                "....#..#####.#..", "........#.#....."),
    "fusion":  ("...........#....", "............#...", "..############..",
                "............#...", "...........#...."),
}


class ExperimentalCardIcons(unittest.TestCase):
    def test_vanilla_body_and_distinct_corner_markers(self):
        for effect, body in BODIES.items():
            with self.subTest(effect=effect), Image.open(ICONS / (effect + "_bolt_icon.png")) as card:
                self.assertEqual(card.size, (16, 16))
                alpha = card.convert("RGBA").getchannel("A")
                rows = tuple("".join("#" if alpha.getpixel((x, y)) else "." for x in range(16))
                             for y in range(8, 16))
                self.assertEqual(rows, ("." * 16,) + body + ("." * 16,) * 2)
                corner = alpha.crop((0, 0, 16, 8))
                left, top, right, bottom = corner.getbbox()
                self.assertTrue(1 <= left < right <= 8 and 1 <= top < bottom <= 8)
                # The fission halves open around an empty centre. Fusion meets in a bright core.
                self.assertEqual(bool(corner.getpixel((4, 4))), effect == "fusion")

    def test_sniper_cards_use_vanilla_lance_shape_and_their_existing_badges(self):
        # The five occupied rows of the native LANCE card, shifted down to leave the badge clear.
        lance = ("........#####...", "..........####..", ".##############.",
                 "..........####..", "........#####...")
        for family in ("fission", "fusion"):
            with self.subTest(family=family), Image.open(ICONS / (family + "_sniper_icon.png")) as sniper, \
                    Image.open(ICONS / (family + "_bolt_icon.png")) as starter:
                self.assertEqual(sniper.size, (16, 16))
                self.assertEqual(sniper.crop((0, 0, 16, 8)).tobytes(), starter.crop((0, 0, 16, 8)).tobytes())
                body = sniper.crop((0, 8, 16, 16)).convert("RGBA")
                rows = tuple("".join("#" if body.getpixel((x, y))[3] else "." for x in range(16))
                             for y in range(8))
                self.assertEqual(rows, ("." * 16,) + lance + ("." * 16,) * 2)
                starter_body = starter.crop((0, 8, 16, 16)).convert("RGBA")
                self.assertEqual({colour for _, colour in body.getcolors()},
                                 {colour for _, colour in starter_body.getcolors()})

    def test_rockets_keep_the_native_buckshot_fan_and_missile_hull(self):
        # BUCKSHOT's three muzzle-facing tips leave the upper left clear for the badge.
        # The native MISSILE shifts down three pixels, preserving its red/grey paint regions.
        blank = "." * 16
        swarm = (blank, "............##..", "..........#.##..", "...........#....",
                 blank, blank, blank, "..........#..##.", ".#######.#.####.", blank,
                 "...##...........", ".....##.........", ".......#.#......",
                 "..........#.##..", "............##..", blank)
        missile = (blank,) * 8 + ("..###...........", "..####..........", "...#########....",
                                  "..###########...", "...#########....", "..####..........",
                                  "..###...........", blank)
        for family in ("fission", "fusion"):
            with Image.open(ICONS / (family + "_bolt_icon.png")) as starter:
                badge = starter.convert("RGBA").crop((0, 0, 9, 8))
            for stem, silhouette in (("rocket_swarm", swarm), ("missile", missile)):
                with self.subTest(family=family, stem=stem), Image.open(ICONS / (family + "_" + stem + "_icon.png")) as icon:
                    self.assertEqual(icon.size, (16, 16))
                    body = icon.convert("RGBA")
                    self.assertEqual(body.crop((0, 0, 9, 8)).tobytes(), badge.tobytes())
                    body.paste((0, 0, 0, 0), (0, 0, 9, 8))
                    self.assertEqual(tuple("".join("#" if body.getpixel((x, y))[3] else "." for x in range(16))
                                           for y in range(16)), silhouette)
                    if stem == "missile":
                        colors = {rgb for _, rgb in body.getcolors()}
                        self.assertTrue({(135, 135, 135, 255), (167, 167, 167, 255)} <= colors)
                        self.assertNotIn((207, 51, 51, 255), colors)


if __name__ == "__main__":
    unittest.main()
