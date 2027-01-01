"""The wall of the album: one painted tile for each small secret, the flower that completes the wall, and the corners that make whole flowers where four tiles meet.

    python3 tools/album.py [sheet to look at.svg]

All drawings are our own, as shapes on a field of 100 by 100, so they are sharp at any size. The colours are those of the painted tiles of Jerusalem: cobalt first,
turquoise beside it, accents of red, on white (https://www.jerusalemtourism.org/armenian-ceramics-jerusalem/). A tile that waits for its colours is bare clay with
only its drawing on it, as in a workshop there (https://www.jerusalemstory.com/en/blog/four-generations-and-100-years-ceramic-artistry-balian-design-studio);
the app takes the colours away (`Tile` in Features/Album/Tile.swift), so there is one drawing of each.
"""
import json, re, sys
from pathlib import Path

HERE = Path(__file__).parent
ASSETS = HERE.parent / 'JerusalemCat/Assets.xcassets'
C, T, R, W = '#183E8C', '#1F7F88', '#BA3E2C', '#F7F4EA'     # cobalt, turquoise, brick, and the white of the glaze

# by the name that the save keeps (Album.secrets)
SECRETS = {
    # an arched window with its sill
    'courtyard': f'<path fill="{C}" d="M30 74V46a20 20 0 0 1 40 0v28z"/><path fill="{T}" d="M38 74V48a12 12 0 0 1 24 0v26z"/><path fill="none" stroke="{W}" stroke-width="2.5" d="M50 37v37M38 54h24"/><path fill="{R}" d="M24 74h52v6H24z"/>',
    # a drop
    'cistern': f'<path fill="{T}" d="M50 24c9 13 17 21 17 32a17 17 0 0 1-34 0c0-11 8-19 17-32z"/><path fill="none" stroke="{W}" stroke-width="4" stroke-linecap="round" d="M41 58a9 9 0 0 0 9 9"/>',
    # a signpost
    'names': f'<path fill="{C}" d="M47 26h6v50h-6z"/><path fill="{R}" d="M30 32h34l8 8-8 8H30z"/><path fill="{C}" d="M70 52H40l-7 6 7 6h30z"/>',
    # a moon over a nap
    'montefiore': f'<path fill="{C}" d="M58 26a25 25 0 1 0 16 40 21 21 0 0 1-16-40z"/><circle fill="{R}" cx="68" cy="40" r="4.5"/>',
    # a house
    'seventy': f'<path fill="{C}" d="M26 52l24-22 24 22v24H26z"/><path fill="{W}" d="M34 56h9v9h-9zM57 56h9v9h-9zM45.5 60h9v16h-9z"/>',
    # a crown
    'roof': f'<path fill="{R}" d="M28 68l-4-30 14 12 12-20 12 20 14-12-4 30z"/><path fill="{C}" d="M28 72h44v5H28z"/>',
    # a paw
    'kittens': f'<g fill="{C}"><ellipse cx="32" cy="48" rx="6" ry="8"/><ellipse cx="44" cy="36" rx="6" ry="8.5"/><ellipse cx="57" cy="36" rx="6" ry="8.5"/><ellipse cx="69" cy="48" rx="6" ry="8"/><path d="M50.5 50c-9 0-16 8-16 15 0 6 4 8 8 7 3-.4 5-1.4 8-1.4s5 1 8 1.4c4 1 8-1 8-7 0-7-7-15-16-15z"/></g>',
    # two neighbours
    'neighbours': f'<circle fill="{C}" cx="39" cy="38" r="8"/><path fill="{C}" d="M25 74c0-14 6-22 14-22s14 8 14 22z"/><circle fill="{R}" cx="63" cy="42" r="7"/><path fill="{R}" d="M56 74c0-7-1-12-3-16 2-3 6-5 10-5 7 0 12 8 12 21z"/>',
    # a pomegranate
    'pomegranates': f'<path fill="{R}" d="M50 38c14 0 22 9 22 20S62 78 50 78 28 69 28 58s8-20 22-20z"/><path fill="{R}" d="M41 39l-3-14 8 6 4-7 4 7 8-6-3 14z"/><path fill="none" stroke="{W}" stroke-width="4" stroke-linecap="round" d="M38 58a12 12 0 0 1 9-11"/>',
    # a cushion
    'corners': f'<path fill="{T}" d="M28 42c12-6 32-6 44 0 5 8 5 18 0 26-12 6-32 6-44 0-5-8-5-18 0-26z"/><path fill="none" stroke="{W}" stroke-width="3.5" stroke-linecap="round" d="M40 49l20 12M60 49L40 61"/>',
    # a large paw and a small one
    'courtyard-return': f'<g fill="{C}"><ellipse cx="28" cy="45" rx="4.5" ry="6"/><ellipse cx="37" cy="36" rx="4.5" ry="6.5"/><ellipse cx="47" cy="38" rx="4.5" ry="6.5"/><ellipse cx="53" cy="49" rx="4" ry="6"/><path d="M39 48c-7 0-12 6-11 11 1 4 4 5 7 5s6 1 8 2c4 1 7-1 7-5 0-6-5-13-11-13z"/></g>'
                        f'<g fill="{R}"><ellipse cx="60" cy="64" rx="3" ry="4"/><ellipse cx="66" cy="58" rx="3" ry="4.3"/><ellipse cx="73" cy="59" rx="3" ry="4.3"/><ellipse cx="77" cy="66" rx="2.7" ry="4"/><path d="M68 66c-5 0-8 4-7 7 1 3 3 3 5 3s4 1 5 1c3 0 5-1 5-4 0-3-4-7-8-7z"/></g>',
    # what completes the wall
    'flower': f'<path fill="{T}" d="M50 26c6 8 6 16 0 24-6-8-6-16 0-24zM50 74c6-8 6-16 0-24-6 8-6 16 0 24zM26 50c8-6 16-6 24 0-8 6-16 6-24 0zM74 50c-8-6-16-6-24 0 8 6 16 6 24 0z"/><circle fill="{R}" cx="50" cy="50" r="6"/>',
}
# one colour, which the app gives them
CORNERS = '<g fill="none" stroke="#000" stroke-width="3"><path d="M0 20A20 20 0 0 0 20 0M100 20A20 20 0 0 1 80 0M0 80a20 20 0 0 1 20 20M100 80a20 20 0 0 0-20 20"/></g>' \
          '<path d="M0 0h9A9 9 0 0 1 0 9zM100 0v9a9 9 0 0 1-9-9zM0 100v-9a9 9 0 0 1 9 9zM100 100h-9a9 9 0 0 1 9-9z"/><path d="M50 3l5 6-5 6-5-6zM50 85l5 6-5 6-5-6zM3 50l6-5 6 5-6 5zM85 50l6-5 6 5-6 5z"/>'


def svg(shapes, side=108): return f'<svg xmlns="http://www.w3.org/2000/svg" width="{side}" height="{side}" viewBox="0 0 100 100">{shapes}</svg>\n'


def save(name, shapes, **more):
    folder = ASSETS / f'Album/{name}.imageset'
    folder.mkdir(parents=True, exist_ok=True)
    (folder / f'{name}.svg').write_text(svg(shapes))
    (folder / 'Contents.json').write_text(json.dumps({'images': [{'filename': f'{name}.svg', 'idiom': 'universal'}], 'info': {'author': 'xcode', 'version': 1},
                                                      'properties': {'preserves-vector-representation': True, **more}}, indent=2))


if __name__ == '__main__':
    known = re.findall(r'Secret\(id: "([^"]+)"', (HERE.parent / 'JerusalemCat/World/Album.swift').read_text())
    missing = [k for k in known if k not in SECRETS]
    for name, shapes in SECRETS.items(): save(f'secret-{name}', shapes)
    save('tile-corners', CORNERS, **{'template-rendering-intent': 'template'})
    (ASSETS / 'Album/Contents.json').write_text(json.dumps({'info': {'author': 'xcode', 'version': 1}}, indent=2))
    if len(sys.argv) > 1:       # a sheet of all of them, painted
        cells = ''.join(f'<svg x="{i % 4 * 100}" y="{i // 4 * 100}" width="100" height="100" viewBox="0 0 100 100"><rect width="100" height="100" fill="{W}"/><g color="{C}">{CORNERS.replace("#000", C)}</g>{s}</svg>' for i, s in enumerate(SECRETS.values()))
        Path(sys.argv[1]).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="864" height="648" viewBox="0 0 400 300" fill="{C}">{cells}</svg>')
    print(f'{len(SECRETS)} drawings' + (f', NO DRAWING FOR {missing}' if missing else '')); sys.exit(bool(missing))
