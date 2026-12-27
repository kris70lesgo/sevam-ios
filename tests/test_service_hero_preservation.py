"""Check that service hero repairs leave the captured photo below controls intact."""
from pathlib import Path
import unittest
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[1]
SERVICES = {
    3: "bathroom-cleaning", 4: "dusting", 5: "sweeping", 6: "utensils",
    7: "fridge", 8: "kitchen", 9: "kitchen-prep", 10: "balcony", 11: "fan",
}


class ServiceHeroPreservationTests(unittest.TestCase):
    def test_original_photo_below_controls(self):
        for service_id, name in SERVICES.items():
            with self.subTest(service=name):
                with Image.open(ROOT / f"reference-captures/pronto-{name}-original-mirror.jpg") as image:
                    reference = image.convert("RGB").crop((16, 277, 636, 628))
                with Image.open(ROOT / f"ProntoClone/Assets.xcassets/LiveDetail{service_id}.imageset/hero.png") as image:
                    self.assertEqual(image.size, (620, 551))
                    hero = image.convert("RGB").crop((0, 200, 620, 551))
                self.assertIsNone(ImageChops.difference(reference, hero).getbbox())


if __name__ == "__main__":
    unittest.main()
