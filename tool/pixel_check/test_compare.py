from contextlib import redirect_stderr
from io import StringIO
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from PIL import Image

import compare


class CompareTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.off = Image.new("RGB", (26, 20), "white")
        self.on = self.off.copy()
        self.on.paste("red", (10, 9, 14, 12))
        self.mask = Image.new("L", self.off.size, 255)
        self.mask.paste(0, (10, 9, 14, 12))

    def compare(self):
        for name, image in [("on", self.on), ("off", self.off), ("mask", self.mask)]:
            image.save(self.root / (name + ".png"))
        return subprocess.run(
            [sys.executable, Path(__file__).with_name("compare.py").resolve(),
             "on.png", "off.png", "mask.png"],
            cwd=self.root, env={**os.environ, "TMPDIR": str(self.root),
                                "TEMP": str(self.root), "TMP": str(self.root)},
            capture_output=True, text=True,
        )

    def test_decoration_entirely_inside_mask(self):
        result = self.compare()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("outside=0", result.stdout)
        self.assertEqual(len(list(self.root.glob("*.png"))), 3)

    def test_shift_and_one_level_blue_change(self):
        self.on = self.off.copy()
        self.on.paste("red", (12, 9, 16, 12))
        self.mask.putpixel((14, 9), 1)  # A partially exposed edge counts.
        self.on.putpixel((0, 15), (255, 255, 254))
        result = self.compare()
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("outside=7", result.stdout)
        self.assertIn("first=(14, 9)", result.stdout)
        with Image.open(next(self.root.glob("pixel-leak-*.png"))) as crop:
            self.assertEqual(crop.size, (272, 136))  # Two 17x17 patches at 8x.
            self.assertEqual(crop.getpixel((64, 64)), (255, 0, 0))
            self.assertEqual(crop.getpixel((200, 64)), (255, 255, 255))
            self.assertEqual(crop.getpixel((192, 64)), (0, 0, 0))

    def test_identical_frames_are_inconclusive(self):
        self.on = self.off
        result = self.compare()
        self.assertEqual(result.returncode, 2)
        self.assertIn("identical frames", result.stderr)

    def test_misaligned_grid_size_is_invalid(self):
        self.mask = self.mask.resize((13, 10))
        result = self.compare()
        self.assertEqual(result.returncode, 2)
        self.assertIn("pixel dimensions", result.stderr)

    def test_transparent_frame_is_invalid(self):
        self.on = self.on.convert("RGBA")
        self.on.putpixel((0, 0), (255, 0, 0, 0))
        result = self.compare()
        self.assertEqual(result.returncode, 2)
        self.assertIn("fully opaque", result.stderr)

    def test_mask_without_an_exposed_pixel_is_invalid(self):
        self.mask = Image.new("1", self.on.size)
        result = self.compare()
        self.assertEqual(result.returncode, 2)
        self.assertIn("no exposed pixels", result.stderr)

    def test_pillow_size_rejection_is_an_input_error(self):
        frame = self.root / "frame.png"
        self.off.save(frame)
        with patch.object(Image, "MAX_IMAGE_PIXELS", 100), redirect_stderr(StringIO()):
            with self.assertRaises(SystemExit) as result:
                compare.main([str(frame)] * 3)
        self.assertEqual(result.exception.code, 2)

    def test_codec_error_during_conversion_is_an_input_error(self):
        frame = self.root / "frame.png"
        self.off.save(frame)
        with patch.object(Image.Image, "convert", side_effect=IndexError("invalid metadata")):
            with redirect_stderr(StringIO()) as message, self.assertRaises(SystemExit) as result:
                compare.main([str(frame)] * 3)
        self.assertEqual(result.exception.code, 2)
        self.assertIn("invalid metadata", message.getvalue())


if __name__ == "__main__":
    unittest.main()
