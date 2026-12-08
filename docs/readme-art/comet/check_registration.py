"""Check the seated cover and badge against the original reference rasters.
Requires Node.js, Pillow and resvg-py. Optionally pass the simulator capture directory
to also compare the clock and indicators with the unmodified raw simulator PNG.
"""
import argparse
from base64 import b64decode
from io import BytesIO
from pathlib import Path
import json
import subprocess
import tempfile
from xml.etree import ElementTree

from PIL import Image, ImageChops
from resvg_py import svg_to_bytes


HERE = Path(__file__).resolve().parent
XLINK = "{http://www.w3.org/1999/xlink}href"
EXPORT = r"""
const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const [picker,out]=process.argv.slice(1),html=fs.readFileSync(picker,'utf8');
const model=vm.runInNewContext(html.match(/<script id="model">([\s\S]*?)<\/script>/)[1]+'\nstudyModel();');
const {cx,cy}=model.geometry, {base,svg,seat,P}=model;
const put=(name,data)=>fs.writeFileSync(path.join(out,name),data);
for(let font=0;font<8;font++)for(let color=0;color<8;color++){
  const state={...base,font,color,glow:8};
  const move=s=>'<g transform="translate('+cx+' '+cy+')">'+s+'</g>';
  put('capsule-'+font+'-'+color+'.svg',svg([0,0,393,66],move(model.badge(state)),'Capsule','Registration'));
  if(!color)put('ink-'+font+'.svg',svg([0,0,393,66],move(model.pill(state).ink),'Ink','Registration'));
}
put('header.svg',svg([0,0,393,66],'<rect width="393" height="66" fill="white"/>'+model.nativeHeader(base,false),'Status','Registration',true));
put('seat.json',JSON.stringify(seat.map(q=>P(...q))));
for(const [name,d] of [['deck',model.landPath],['lens',model.lensPath],['housing',model.topOuter.map((p,i)=>(i?'L':'M')+p.join(' ')).join(' ')+'Z']]){
  put(name+'.svg',svg(model.view,'<g transform="matrix(.91 -.20 .52 .48 0 0)"><path d="'+d+'" fill="white" fill-rule="evenodd"/></g>',name,'Registration'));
}
put('view.json',JSON.stringify(model.view));
"""


def raster(file, width):
    return Image.open(BytesIO(svg_to_bytes(svg_path=str(file), width=width))).convert("RGBA")


def embedded(root, name):
    node = root.find(f".//*[@id='{name}']")
    return Image.open(BytesIO(b64decode(node.attrib[XLINK].split(",", 1)[1]))).convert("RGB")


def check(work, native):
    subprocess.run(["node", "-e", EXPORT, str(HERE / "picker.html"), str(work)], check=True)
    reference = ElementTree.parse(HERE.parent / "exploded-view.svg")
    display = embedded(reference, "phone")
    raw = embedded(reference, "capture")
    if native:
        display = Image.open(native / "iphone-15-pro-black.png").convert("RGB").crop((0, 0, 1179, 198))
        raw = Image.open(native / "iphone-15-pro-ignored.png").convert("RGB").crop((0, 0, 1179, 198))
    # Isolate the central silhouette without the outer screen corner mask.
    central = ImageChops.invert(display.convert("L").crop((360, 0, 820, 170))).getbbox()
    center = (360 + (central[0] + central[2]) / 2, (central[1] + central[3]) / 2)
    assert center == (589.5, 89)
    outside = display.convert("L").point(lambda v: 255 if v else 0)
    for f in work.glob("capsule-*.svg"):
        alpha = raster(f, 1179).getchannel("A")
        assert ImageChops.multiply(alpha, outside).getbbox() is None, f.name
        a, b, c, d = alpha.getbbox()
        assert ((a+c)/2, (b+d)/2) == center, f.name
    for f in work.glob("ink-*.svg"):
        a, b, c, d = raster(f, 1179).getchannel("A").getbbox()
        assert abs((a+c)/2-center[0]) <= .5 and abs((b+d)/2-center[1]) <= .5, f.name
    rendered = raster(work / "header.svg", 1179).convert("RGB")
    for box in ((0, 20, 390, 160), (790, 20, 1179, 160)):
        assert ImageChops.difference(rendered.crop(box), raw.crop(box)).getbbox() is None, box
    view = json.loads((work / "view.json").read_text())
    width = round(view[2] * 2)
    lens = raster(work / "lens.svg", width).getchannel("A")
    housing = raster(work / "housing.svg", width).getchannel("A")
    assert ImageChops.multiply(lens.point(lambda v: 255 if v >= 200 else 0),
                               housing.point(lambda v: 255 if v < 100 else 0)).getbbox() is None
    deck = raster(work / "deck.svg", width).getchannel("A")
    seat = json.loads((work / "seat.json").read_text())
    for a, b in zip(seat, seat[1:]):
        for t in (0, .25, .5, .75, 1):
            x, y = [round(2 * (a[j]*(1-t) + b[j]*t - view[j])) for j in (0, 1)]
            assert deck.crop((x-2, y-2, x+3, y+3)).getextrema()[1] > 100, (x, y)
    print("Centered capsules and wordmarks, native status items, lens containment and full seat verified.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-dir", type=Path)
    with tempfile.TemporaryDirectory() as work:
        check(Path(work), parser.parse_args().native_dir)
