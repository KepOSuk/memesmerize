"""Recompose une planche générée en grille stricte : alpha nettoyé, cellules égales, sol commun.

Ne redessine rien : découpe et repositionne les sprites.

    python normalize_sheet.py brut.png planche.png --layout 5x2 --gif apercu.gif --once
    python normalize_sheet.py demi1.png demi2.png planche.png --layout 5x1 --columns 5
"""

import argparse
import math
from pathlib import Path

from PIL import Image

PADDING = 8


def clean_alpha(image):
    alpha = image.getchannel("A").point(lambda a: 0 if a <= 16 else 255 if a >= 240 else a)
    image.putalpha(alpha)
    return image


def bands(mask, horizontal, expected, label):
    """Intervalles occupés le long d'un axe, séparés par du vide."""
    length = mask.height if horizontal else mask.width
    runs, start = [], None
    for i in range(length + 1):
        filled = False
        if i < length:
            box = (0, i, mask.width, i + 1) if horizontal else (i, 0, i + 1, mask.height)
            filled = mask.crop(box).getbbox() is not None
        if filled and start is None:
            start = i
        elif not filled and start is not None:
            # Ignore les poussières isolées.
            if i - start > length * 0.02:
                runs.append((start, i))
            start = None
    if len(runs) != expected:
        raise SystemExit(
            f"{label} : {len(runs)} bande(s) détectée(s), {expected} attendue(s). "
            "Sprites qui se touchent, frame manquante ou détail détaché : "
            "vérifier la planche ou la régénérer avec plus d'espace."
        )
    return runs


def extract(path, columns, rows):
    image = Image.open(path).convert("RGBA")
    image = clean_alpha(image)
    mask = image.getchannel("A").point(lambda a: 255 if a > 128 else 0)
    if mask.getpixel((0, 0)):
        raise SystemExit(f"{path} : fond opaque, un fond transparent est requis")

    frames = []
    for top, bottom in bands(mask, True, rows, f"{path} lignes"):
        strip = mask.crop((0, top, mask.width, bottom))
        row = []
        for left, right in bands(strip, False, columns, f"{path} colonnes"):
            x0, y0, x1, y1 = strip.crop((left, 0, right, strip.height)).getbbox()
            box = (left + x0, top + y0, left + x1, top + y1)
            row.append((image.crop(box), box[3]))
        ground = max(base for _, base in row)
        frames += [(sprite, ground - base) for sprite, base in row]
    return frames


def anchor_x(sprite):
    """Centre du haut du corps : les jambes qui s'étendent ne décalent pas le personnage."""
    left, _, right, _ = sprite.crop((0, 0, sprite.width, round(sprite.height * 0.4))).getbbox()
    return (left + right) // 2


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", type=Path, nargs="+", help="planche(s) brute(s), dans l'ordre")
    parser.add_argument("output", type=Path)
    parser.add_argument("--layout", required=True, help="grille de chaque entrée, ex. 5x2")
    parser.add_argument("--columns", type=int, help="colonnes en sortie (défaut : --layout)")
    parser.add_argument("--snap", type=int, default=6, help="écart au sol (px) traité comme du bruit")
    parser.add_argument("--gif", type=Path, help="aperçu animé")
    parser.add_argument("--fps", type=int, default=10)
    parser.add_argument("--once", action="store_true", help="GIF sans boucle")
    args = parser.parse_args()

    for target in (args.output, args.gif):
        if target and target.exists():
            raise SystemExit(f"{target} existe déjà")

    columns, rows = map(int, args.layout.lower().split("x"))
    frames = [f for path in args.inputs for f in extract(path, columns, rows)]
    frames = [(sprite, 0 if air <= args.snap else air) for sprite, air in frames]

    anchors = [anchor_x(sprite) for sprite, _ in frames]
    half = max(max(a, sprite.width - a) for (sprite, _), a in zip(frames, anchors))
    cell_width = 2 * (half + PADDING)
    cell_height = max(sprite.height + air for sprite, air in frames) + 2 * PADDING

    cells = []
    for (sprite, air), anchor in zip(frames, anchors):
        cell = Image.new("RGBA", (cell_width, cell_height))
        cell.paste(sprite, (cell_width // 2 - anchor, cell_height - PADDING - air - sprite.height))
        cells.append(cell)

    out_columns = args.columns or columns
    sheet = Image.new(
        "RGBA", (out_columns * cell_width, math.ceil(len(cells) / out_columns) * cell_height)
    )
    for i, cell in enumerate(cells):
        sheet.paste(cell, (i % out_columns * cell_width, i // out_columns * cell_height))
    sheet.save(args.output)

    if args.gif:
        background = Image.new("RGBA", (cell_width, cell_height), (110, 120, 130, 255))
        previews = [Image.alpha_composite(background, c).convert("RGB") for c in cells]
        options = {} if args.once else {"loop": 0}
        previews[0].save(
            args.gif,
            save_all=True,
            append_images=previews[1:],
            duration=round(1000 / args.fps),
            **options,
        )

    print(f"{len(cells)} frames, cellule {cell_width}x{cell_height}, planche {sheet.width}x{sheet.height}")
    print("Hauteurs :", [sprite.height for sprite, _ in frames])


if __name__ == "__main__":
    main()
