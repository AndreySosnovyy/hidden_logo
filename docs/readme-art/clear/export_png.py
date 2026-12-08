"""Export the selected transparent PNG. Requires Pillow, resvg-py and imagequant."""
from io import BytesIO
from pathlib import Path

from imagequant import quantize_pil_image
from PIL import Image
from resvg_py import svg_to_bytes


def main():
    directory = Path(__file__).resolve().parent
    data = svg_to_bytes(svg_path=str(directory / "clean.svg"), width=1440)
    with Image.open(BytesIO(data)) as image:
        indexed = quantize_pil_image(image.convert("RGBA"), dithering_level=0)
        indexed.save(directory / "clean.png", optimize=True)


if __name__ == "__main__":
    main()
