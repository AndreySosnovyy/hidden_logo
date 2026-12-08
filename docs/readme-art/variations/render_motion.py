"""Rebuild the live-layer GIF with Pillow and resvg-py (Helvetica Neue and Menlo on macOS)."""

from base64 import b64encode
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image, ImageSequence
from resvg_py import svg_to_bytes


def main():
    directory = Path(__file__).resolve().parent
    scene = ET.parse(directory / "06-live-layer.svg")
    svg = "http://www.w3.org/2000/svg"
    xlink = "http://www.w3.org/1999/xlink"
    ET.register_namespace("", svg)
    ET.register_namespace("xlink", xlink)
    widget = scene.find(f".//{{{svg}}}image[@id='live-widget']")
    if widget is None:
        raise ValueError("Missing live-widget image in the projected app layer")

    frames = []
    with Image.open(directory.parent / "animated-mark.gif") as sample:
        for frame in ImageSequence.Iterator(sample):
            png = BytesIO()
            frame.convert("RGB").save(png, format="PNG")
            data = b64encode(png.getvalue()).decode("ascii")
            widget.set(f"{{{xlink}}}href", "data:image/png;base64," + data)
            source = ET.tostring(scene.getroot(), encoding="unicode")
            rendered = svg_to_bytes(svg_string=source, width=1200)
            with Image.open(BytesIO(rendered)) as picture:
                frames.append(picture.convert("RGB"))

    # One palette keeps the native status bar and the static schematic steady.
    palette = frames[0].quantize(colors=256)
    forward = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    sequence = forward + forward[-2::-1]
    durations = [100] * len(sequence)
    for stop in (0, len(forward) - 1, len(sequence) - 1):
        durations[stop] = 300
    sequence[0].save(
        directory / "06-live-layer.gif",
        save_all=True,
        append_images=sequence[1:],
        duration=durations,
        disposal=1,
        optimize=True,
    )


if __name__ == "__main__":
    main()
