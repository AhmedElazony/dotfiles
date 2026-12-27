"""Read the local wallpaper library and derive a hue from a small image sample."""
import colorsys
import json
from pathlib import Path
import sys


def library():
    home = Path.home()
    roots = [home / '.local/share/wallpapers', home / 'wallpapers', home / 'Pictures/Wallpapers']
    images = {p for root in roots for p in root.rglob('*')
              if p.suffix.lower() in {'.jpg', '.jpeg', '.png', '.webp', '.avif'} and p.is_file()}
    return [{'path': str(p), 'url': p.as_uri(), 'name': p.name}
            for p in sorted(images, key=lambda p: p.stat().st_mtime, reverse=True)]


def palette(path):
    from PIL import Image
    with Image.open(path) as img:
        img.thumbnail((128, 128))
        sample = img.convert('RGB').quantize(colors=12).convert('RGB')
    candidates = []
    for count, rgb in sample.getcolors():
        h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in rgb))
        candidates.append((count ** .55 * s * v, h, s))
    score, hue, saturation = max(candidates)
    if score < .5:
        hue, saturation = .63, .65
    return {'hue': hue, 'saturation': min(.82, max(.48, saturation))}


if __name__ == '__main__':
    print(json.dumps(library() if sys.argv[1] == 'list' else palette(sys.argv[2])))
