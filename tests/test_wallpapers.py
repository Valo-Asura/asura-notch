"""Run with python3 -IB -m unittest discover -s tests."""
import importlib.util
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

path = Path(__file__).resolve().parents[1] / "plugins/asura.bar/island/wallpapers.py"
spec = importlib.util.spec_from_file_location("wallpapers", path)
wallpapers = importlib.util.module_from_spec(spec)
spec.loader.exec_module(wallpapers)


class Carousel(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.state = Path(temp.name)
        self.collection = self.state / "omarchy/current/theme/backgrounds"
        self.collection.mkdir(parents=True)
        self.photos = self.state / "Blue # night"
        self.photos.mkdir()
        self.image = self.photos / "Sky # 1.WEBP"
        self.image.touch()
        (self.photos / "Dawn.png").touch()

    def test_initial_current_and_saved_choice(self):
        (self.state / "omarchy/current/background").symlink_to(self.image)
        for saved in ("", str(self.image)):
            result = wallpapers.listing("", saved, self.state)
            self.assertEqual(result["folder"], str(self.photos))
            self.assertEqual(result["items"][result["selected"]], [self.image.name, False])

    def test_failed_or_missing_folder(self):
        missing = str(self.state / "gone")
        self.assertIn("error", wallpapers.listing(missing, "", self.state))
        fallback = wallpapers.listing("", missing + "/sky.png", self.state)
        self.assertEqual(fallback["folder"], str(self.collection))
        self.assertEqual(fallback["items"], [])

    def test_missing_image_retains_its_folder(self):
        self.image.unlink()
        result = wallpapers.listing("", str(self.image), self.state)
        self.assertEqual(result["items"], [["Dawn.png", False]])
        self.assertEqual(result["selected"], 0)

    def test_browsing_and_literal_filenames(self):
        for name in ("<b>art.png", ".private.png", "notes.txt"):
            (self.collection / name).touch()
        (self.collection / "Z").mkdir()
        result = wallpapers.listing(str(self.collection), str(self.image), self.state)
        self.assertEqual(result["items"], [["Z", True], ["<b>art.png", False]])
