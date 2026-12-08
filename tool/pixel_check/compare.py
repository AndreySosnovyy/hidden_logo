"""Find changed pixels outside an independently measured cutout in two PNG frames."""

import argparse
import sys
import tempfile

from PIL import Image, ImageChops


def load_png(path, *, mask=False):
    try:
        with open(path, "rb") as stream, Image.open(stream, formats=["PNG"]) as image:
            # Pillow decodes 16-bit RGB PNGs as 8-bit RGB. Reject that lossy input.
            stream.seek(24)  # PNG IHDR bit depth
            depth = stream.read(1)
            if image.n_frames != 1 or "transparency" in image.info:
                raise ValueError("expected a single frame without transparency")
            if mask:
                if image.mode not in ("1", "L") or depth not in (b"\x01", b"\x08"):
                    raise ValueError("expected a 1-bit or 8-bit grayscale mask")
                return image.convert("L")
            if image.mode not in ("RGB", "RGBA") or depth != b"\x08":
                raise ValueError("expected an 8-bit RGB or RGBA frame")
            if image.mode == "RGBA" and image.getchannel("A").getextrema()[0] != 255:
                raise ValueError("the frame must be fully opaque")
            return image.convert("RGB")
    except Exception as error:
        # A decoder can reject a PNG during open or conversion, with different
        # exception types. Keep all input failures distinct from a measured leak.
        raise ValueError(f"{path}: {error}") from error


def compare(on, off, visibility):
    if on.size != off.size or on.size != visibility.size:
        raise ValueError("frames and mask must have identical pixel dimensions")
    if not visibility.getbbox():
        raise ValueError("mask contains no exposed pixels")
    red, green, blue = ImageChops.difference(on, off).split()
    changed = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    if not changed.getbbox():
        raise ValueError("identical frames: check that the logo was painted")
    # Any channel change matters wherever the mask has any exposure.
    return ImageChops.darker(changed, visibility).point(lambda n: 255 if n else 0)


def report_leak(on, outside):
    y = outside.getbbox()[1]
    row = outside.crop((0, y, on.width, y + 1))
    x = row.getbbox()[0]
    box = (max(0, x - 8), max(0, y - 8), min(on.width, x + 9), min(on.height, y + 9))
    patch = on.crop(box)
    pair = Image.new("RGB", (patch.width * 2, patch.height))
    pair.paste(patch)
    pair.paste(outside.crop(box), (patch.width, 0))
    zoom = pair.resize((pair.width * 8, pair.height * 8), Image.Resampling.NEAREST)
    with tempfile.NamedTemporaryFile(prefix="pixel-leak-", suffix=".png", delete=False) as output:
        zoom.save(output, format="PNG")
    print(f"first=({x}, {y}) crop_origin=({box[0]}, {box[1]})")
    print(output.name)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("on", help="frame with the logo")
    parser.add_argument("off", help="frame without the logo")
    parser.add_argument("mask", help="grayscale visibility: 0 hidden, 1..255 exposed")
    args = parser.parse_args(argv)
    try:
        on = load_png(args.on)
        outside = compare(on, load_png(args.off), load_png(args.mask, mask=True))
        count = outside.histogram()[255]
        print(f"outside={count}")
        if count:
            report_leak(on, outside)
            return 1
        return 0
    except (ValueError, OSError) as error:
        parser.exit(2, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    sys.exit(main())
