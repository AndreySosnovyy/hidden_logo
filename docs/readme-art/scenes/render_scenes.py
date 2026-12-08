"""Render with Pillow, NumPy and imagequant. GIF compression uses gifsicle on PATH."""
import argparse
from base64 import b64decode
from dataclasses import dataclass
from functools import lru_cache
from io import BytesIO
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
from xml.etree import ElementTree

import numpy as np
from imagequant import quantize_pil_image
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
SOURCES = HERE / "sources"
DEPTH = 150
ASPECT = 2.4
TILE = (159, 75)
SAMPLES = 32


@dataclass(frozen=True)
class Study:
    name: str
    model: str
    yaw: float
    pitch: float
    lift: float
    annotation: str = ""


STUDIES = (
    Study("01-optical-glass", "15", 12, 59, 85),
    Study("02-edge-tabs", "15", -13, 61, 81, "tabs"),
    Study("03-registration", "12", 9, 59, 99, "register"),
    Study("04-projection", "15", -11, 59, 84, "shadow"),
    Study("05-assembly", "15", 8, 59, 87),
)


@lru_cache
def source_image(name):
    with Image.open(SOURCES / name) as image:
        return image.convert("RGBA")


@lru_cache
def sensor(model):
    key, filename, xy = (
        ("notch", "05-two-devices.svg", (248, 0)) if model == "12"
        else ("island", "01-drafting-plate.svg", (401, 33))
    )
    root = ElementTree.parse(HERE.parent / "variations" / filename)
    node = root.find(f".//*[@id='{key}']")
    data = node.attrib["{http://www.w3.org/1999/xlink}href"].split(",", 1)[1]
    with Image.open(BytesIO(b64decode(data))) as image:
        return image.convert("RGBA"), xy


def contour(width, radius):
    # The straight front edge is the cut through the upper part of the handset.
    points = [(0, DEPTH), (0, radius)]
    for cx, start in ((radius, np.pi), (width - radius, 1.5 * np.pi)):
        for angle in np.linspace(start, start + np.pi / 2, 26):
            points.append((cx + radius * np.cos(angle), radius + radius * np.sin(angle)))
    points.append((width, DEPTH))
    return np.asarray(points)


def project(xy, z, study):
    x, y = (xy - (study_width(study) / 2, DEPTH / 2)).T
    yaw, pitch = np.deg2rad([study.yaw, study.pitch])
    u = x * np.cos(yaw) + y * np.sin(yaw)
    along = -x * np.sin(yaw) + y * np.cos(yaw)
    v = along * np.cos(pitch) - z * np.sin(pitch)
    scale = 900 / (900 - along * np.sin(pitch) - z * np.cos(pitch))
    return np.column_stack((u * scale, v * scale))


def study_width(study):
    return 390 if study.model == "12" else 393


def radius_for(study):
    return 45 if study.model == "12" else 53


class Camera:
    def __init__(self, study, width):
        self.study = study
        self.size = (width, round(width / ASPECT))
        outline = contour(study_width(study), radius_for(study))
        frames = [project(outline, z, study) for z in (-4, study.lift)]
        if study.annotation == "tabs":
            lip = np.array([(34, DEPTH + 5), (112, DEPTH + 5)])
            frames += [project(lip, z, study) for z in (-12, study.lift)]
        bounds = np.concatenate(frames)
        lo, hi = bounds.min(axis=0), bounds.max(axis=0)
        self.zoom = min(.94 * width / (hi[0] - lo[0]), .91 * self.size[1] / (hi[1] - lo[1]))
        self.origin = np.array(self.size) / 2 - (lo + hi) / 2 * self.zoom

    def points(self, xy, z):
        return project(np.asarray(xy), z, self.study) * self.zoom + self.origin


def paste_plane(canvas, texture, camera, corners, z):
    quad = camera.points(corners, z)
    lo = np.maximum(0, np.floor(quad.min(axis=0) - 2).astype(int))
    hi = np.minimum(canvas.size, np.ceil(quad.max(axis=0) + 2).astype(int))
    size = tuple(hi - lo)
    if min(size) <= 0:
        return
    w, h = texture.size
    rows, values = [], []
    for (x, y), (u, v) in zip(quad - lo, [(0, 0), (w, 0), (w, h), (0, h)]):
        rows.extend(([x, y, 1, 0, 0, 0, -x*u, -y*u], [0, 0, 0, x, y, 1, -x*v, -y*v]))
        values.extend((u, v))
    coefficients = np.linalg.solve(rows, values)
    warped = texture.transform(size, Image.Transform.PERSPECTIVE, coefficients, Image.Resampling.BICUBIC)
    canvas.alpha_composite(warped, tuple(lo))


def band(canvas, camera, outline, bottom, top, tone):
    low, high = camera.points(outline, bottom), camera.points(outline, top)
    draw = ImageDraw.Draw(canvas)
    yaw = np.deg2rad(camera.study.yaw)
    view = np.array([-np.sin(yaw), np.cos(yaw)])
    for i, j in zip(range(len(outline)), np.roll(np.arange(len(outline)), -1)):
        dx, dy = outline[j] - outline[i]
        length = np.hypot(dx, dy)
        if length < 1e-5:
            continue
        normal = np.array([dy, -dx]) / length
        if normal @ view < -.06:
            continue
        luminance = int(np.clip(tone + 32 * (normal @ [-.65, .35]), 0, 255))
        pts = [tuple(p) for p in (low[i], low[j], high[j], high[i])]
        draw.polygon(pts, fill=(luminance, luminance, luminance, 255))


@lru_cache
def aperture(size, radius, inset=0):
    w, h = size
    result = Image.new("L", size)
    ImageDraw.Draw(result).rounded_rectangle(
        (inset, inset, w-1-inset, h+radius), radius=max(1, radius-inset), fill=255
    )
    return result


def corners(image, bbox):
    # Two short registration marks, kept off the clock and system indicators.
    x1, y1, x2, y2 = bbox
    draw = ImageDraw.Draw(image)
    for x, direction in ((x1, 1), (x2, -1)):
        draw.line([(x, y2-17), (x, y2), (x+direction*22, y2)], fill=(149, 62, 43, 255), width=6)


@lru_cache
def glass(study):
    w, h = study_width(study)*3, DEPTH*3
    y, x = np.mgrid[0:h, 0:w]
    # Two broad reflected bands and a narrow highlight describe the transparent surface.
    s = x/w + .35*y/h
    glint = np.exp(-((s-.47)/.055)**2) + .75*np.exp(-((s-.55)/.018)**2)
    reflected = np.exp(-((s-.19)/.19)**2)
    brightness = np.clip(214 + 56*glint - 26*reflected, 0, 255).astype('uint8')
    alpha = np.clip(53 + 42*glint + 27*reflected, 0, 255).astype('uint8')
    face = Image.fromarray(np.dstack((brightness, brightness, brightness, alpha)))
    outer = aperture((w, h), radius_for(study)*3)
    inner = aperture((w, h), radius_for(study)*3, 5)
    border = Image.new("RGBA", (w, h), (48, 51, 53, 255))
    border.putalpha(ImageChops.subtract(outer, inner))
    face.alpha_composite(border)
    shape, xy = sensor(study.model)
    face.alpha_composite(shape, xy)
    if study.annotation == "register":
        corners(face, (xy[0]-15, 0, xy[0]+shape.width+15, xy[1]+shape.height+12))
    face.putalpha(ImageChops.multiply(face.getchannel("A"), outer))
    return face


def screen(study, phase):
    image = source_image(f"screen-{study.model}.png").copy()
    if study.model == "15" and phase:
        atlas = source_image("widget-frames.png")
        x, y = (phase % 8) * TILE[0], (phase // 8) * TILE[1]
        image.paste(atlas.crop((x, y, x+TILE[0], y+TILE[1])), (511, 52))
    if study.annotation == "shadow":
        shape, xy = sensor(study.model)
        opacity = Image.new("L", image.size)
        opacity.paste(shape.getchannel("A"), xy)
        shade = Image.new("RGBA", image.size, (25, 30, 34, 0))
        shade.putalpha(opacity.filter(ImageFilter.GaussianBlur(6)).point(lambda a: a//5))
        image.alpha_composite(shade)
    if study.annotation == "register":
        corners(image, (496, 0, 675, 90))
    outer = aperture(image.size, radius_for(study)*3)
    rim = Image.new("RGBA", image.size, (54, 57, 59, 255))
    rim.putalpha(ImageChops.subtract(outer, aperture(image.size, radius_for(study)*3, 4)))
    image.alpha_composite(rim)
    image.putalpha(outer)
    return image


@lru_cache
def tab(label):
    w, h = (218 if label == "Flutter UI" else 170), 53
    image = Image.new("RGBA", (w, h))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((1, 0, w-2, h-2), radius=8, fill="#f3f4f4", outline="#555b5e", width=2)
    font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Bold.ttf", 33)
    draw.text((w/2, h/2), label, font=font, fill="#17191b", anchor="mm")
    return image


def render(study, width, opening=1.0, phase=0):
    camera = Camera(study, width)
    w = study_width(study)
    quad = [(0,0), (w,0), (w,DEPTH), (0,DEPTH)]
    outline = contour(w, radius_for(study))
    image = Image.new("RGBA", camera.size)
    for z1, z2, color in [(-3.8,-2.5,65), (-2.5,-1.7,140), (-1.7,0,45)]:
        band(image, camera, outline, z1, z2, color)
    paste_plane(image, screen(study, phase), camera, quad, 0)
    # The model translates the whole glass sheet. Its black native mask hides
    # the Flutter mark when the two surfaces are brought into registration.
    z = 2.7 + (study.lift-2.7)*opening
    for z1, z2, color in [(-2.6,-1.8,90), (-1.8,-.95,195), (-.95,0,123)]:
        band(image, camera, outline, z + z1, z + z2, color)
    paste_plane(image, glass(study), camera, quad, z)
    if study.annotation == "tabs":
        for label, top in (("Flutter UI", 0), ("Glass", z)):
            tag = tab(label)
            left, back = 34, DEPTH-2
            right, front = left+tag.width/3, back+6
            paste_plane(image, tag, camera, [(left,back),(right,back),(right,front),(left,front)],
                        np.array([top+.3, top+.3, top-13, top-13]))
    return image


def ease(t):
    return t*t*t*(10 + t*(-15 + 6*t))


def motion_samples():
    # Holds leave time to inspect both the open assembly and its aligned pose.
    # End at the start of the next cycle, without a duplicate endpoint.
    count = 100
    for i in range(count):
        u = i/count
        if u < .20 or u >= .88:
            opening = 1.0
        elif u < .48:
            opening = 1-ease((u-.20)/.28)
        elif u <= .60:
            opening = 0.0
        else:
            opening = ease((u-.60)/.28)
        yield opening, round(2 * SAMPLES * u) % SAMPLES


def animation(study):
    frames = [render(study, 1080, a, p).resize((720, 300), Image.Resampling.LANCZOS)
              for a, p in motion_samples()]
    # Keep graded transparency for the WebP glass. A small reduction in alpha
    # precision compresses the moving reflection without adding a solid backdrop.
    softened = []
    for frame in frames:
        web = frame.copy()
        web.putalpha(frame.getchannel("A").point([round(round(a*36/255)*255/36) for a in range(256)]))
        softened.append(web)
    softened[0].save(HERE/"05-assembly.webp", save_all=True, append_images=softened[1:],
                     quality=78, alpha_quality=75, method=4, minimize_size=True, duration=40, loop=0)
    # GIF has one transparent palette entry. Composite on white inside the
    # silhouettes to retain the glass reflections on a light README.
    rgb = []
    masks = []
    for frame in frames:
        white = Image.new("RGBA", frame.size, "white")
        white.alpha_composite(frame)
        rgb.append(white.convert("L"))
        masks.append(frame.getchannel("A").point(lambda a: 255 if a < 9 else 0))
    palette = [v for i in range(63) for v in (round(i*255/62),)*3] + [255, 0, 255]
    mapping = [round(i*62/255) for i in range(256)]
    indexed = []
    for luminance, clear in zip(rgb, masks):
        paletted = Image.frombytes("P", luminance.size, luminance.point(mapping).tobytes())
        paletted.putpalette(palette)
        paletted.paste(63, mask=clear)
        indexed.append(paletted)
    with TemporaryDirectory() as work:
        draft = Path(work) / "assembly.gif"
        indexed[0].save(draft, save_all=True, append_images=indexed[1:],
                        duration=40, loop=0, disposal=2, transparency=63, background=63, optimize=False)
        run(["gifsicle", "-O3", str(draft), "-o", str(HERE/"05-assembly.gif")], check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stills-only", action="store_true")
    args = parser.parse_args()
    for study in STUDIES:
        image = render(study, 1920).resize((1440,600), Image.Resampling.LANCZOS)
        quantize_pil_image(image, dithering_level=0).save(HERE/(study.name+".png"), optimize=True)
    if not args.stills_only:
        animation(STUDIES[-1])
