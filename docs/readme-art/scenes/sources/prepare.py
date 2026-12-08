"""Combine capture_sample_test.dart's SCENE_OUTPUT frames with the original status items.

Run python3 prepare.py <SCENE_OUTPUT> from any directory, then render_scenes.py.
The checked-in textures can also be used directly, without Flutter.
"""
import argparse
from base64 import b64decode
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree

from PIL import Image, PngImagePlugin

HERE = Path(__file__).resolve().parent
STATUS_SOURCE = HERE.parents[1] / "variations" / "05-two-devices.svg"


def prepare(captures):
    svg = ElementTree.parse(STATUS_SOURCE)
    for model, image_id in (("12", "capture12"), ("15", "capture")):
        node = svg.find(f".//*[@id='{image_id}']")
        href = node.attrib["{http://www.w3.org/1999/xlink}href"]
        with Image.open(BytesIO(b64decode(href.split(",", 1)[1]))) as native:
            with Image.open(captures / f"{model}-0.png") as original:
                flutter = original.convert("RGB")
            if native.width != flutter.width:
                raise ValueError(f"Native and Flutter widths differ on iPhone {model}")
            # Keep the new widget from Flutter in the center. Only the original
            # clock and radio/battery regions of the status strip are overlaid.
            for left in (0, flutter.width - 330):
                box = (left, 0, left + 330, 160)
                flutter.paste(native.crop(box), (left, 0))
        info = PngImagePlugin.PngInfo()
        info.add_text(
            "Source",
            "Example Recordings layout and waveform in Flutter 3.47.7, rendered through "
            "HiddenLogo in portrait. Native status items from the previously verified iPhone "
            f"{model} simulator crop. Composited illustration.",
        )
        flutter.convert("L").save(HERE / f"screen-{model}.png", optimize=True, pnginfo=info)

    left, top, right, bottom = 511, 52, 670, 127
    width, height = right - left, bottom - top
    sheet = Image.new("L", (8 * width, 4 * height), 255)
    for phase in range(32):
        with Image.open(captures / f"15-{phase}.png") as frame:
            tile = frame.crop((left, top, right, bottom)).convert("L")
        sheet.paste(tile, ((phase % 8) * width, (phase // 8) * height))
    sheet.save(HERE / "widget-frames.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("captures", type=Path)
    prepare(parser.parse_args().captures)
