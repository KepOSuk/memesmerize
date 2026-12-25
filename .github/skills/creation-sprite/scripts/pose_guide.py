"""Guide de poses (mannequin de profil) à fournir en image de référence au générateur.

Jambe PROCHE de la caméra en magenta, jambe LOINTAINE en cyan.

    python pose_guide.py approach guide.png
    python pose_guide.py run guide.png --frames 8 --facing left
    python pose_guide.py approach demi2.png --range 6-10
"""

import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps

NEAR = (230, 0, 200)
FAR = (0, 190, 220)
BODY = (130, 130, 130)
LEG = 70
TORSO = 90
HEAD = 70

# (cuisse, flexion du genou) en degrés ; cuisse positive = vers l'avant.
# Chaque pose : (jambe proche, jambe lointaine, buste, hauteur en l'air, description).
APPROACH = [
    ((10, 0), (-10, 0), 0, 0, "ready stance, both feet flat, NEAR foot slightly ahead"),
    ((35, 50), (10, 45), 15, 0, "anticipation crouch, both feet on the ground, leaning forward"),
    ((65, 95), (-5, 10), 12, 0, "NEAR knee raised forward, FAR foot alone on the ground"),
    ((55, 15), (-25, 10), 15, 0, "NEAR leg stretched far ahead in the air, FAR leg pushing behind"),
    ((30, 5), (-25, 15), 12, 0, "NEAR foot lands AHEAD, FAR foot trails behind"),
    ((0, 5), (10, 90), 10, 0, "weight on NEAR foot, FAR foot lifted and passing behind it"),
    ((-10, 5), (65, 95), 12, 0, "FAR knee raised forward, NEAR foot alone on the ground"),
    ((-25, 10), (55, 15), 15, 0, "FAR leg stretched far ahead in the air, NEAR leg pushing behind"),
    ((-25, 15), (30, 5), -5, 0, "FAR foot lands AHEAD and brakes, NEAR foot trails behind"),
    ((-14, 0), (14, 0), 0, 0, "full stop, both feet flat, FAR foot slightly ahead"),
]

# Demi-cycles : la seconde moitié est générée en échangeant les jambes.
RUN_HALF = {
    "contact": ((35, 10), (-30, 60), 14, 0, "{a} foot lands AHEAD, {b} leg folded behind"),
    "down": ((10, 30), (-10, 95), 16, 0, "weight sinks on {a} foot, {b} foot tucked behind"),
    "passing": ((-5, 15), (35, 100), 14, 0, "{a} leg under the body, {b} knee passing forward"),
    "push": ((-30, 5), (65, 80), 14, 0, "{a} leg pushes off behind, {b} knee high ahead"),
    "flight": ((-35, 60), (45, 25), 12, 30, "airborne, {b} leg reaching AHEAD, {a} leg behind"),
}

WALK_HALF = [
    ((25, 0), (-25, 10), 4, 0, "{a} heel lands AHEAD, {b} foot behind"),
    ((12, 20), (-20, 45), 6, 0, "weight drops on {a} foot, {b} foot leaving the ground"),
    ((0, 0), (15, 60), 4, 0, "standing on {a} leg, {b} leg passing"),
    ((-15, 0), (30, 30), 4, 0, "rising on {a} toe, {b} leg swinging AHEAD"),
]


def mirrored_cycle(half):
    first = [(n, f, lean, air, text.format(a="NEAR", b="FAR")) for n, f, lean, air, text in half]
    second = [(f, n, lean, air, text.format(a="FAR", b="NEAR")) for n, f, lean, air, text in half]
    return first + second


def build_poses(action, frames):
    if action == "approach":
        if frames not in (None, 10):
            raise SystemExit("'approach' compte exactement 10 frames")
        return APPROACH
    if action == "walk":
        if frames not in (None, 8):
            raise SystemExit("'walk' compte exactement 8 frames")
        return mirrored_cycle(WALK_HALF)
    frames = frames or 10
    if frames == 10:
        return mirrored_cycle(list(RUN_HALF.values()))
    if frames == 8:
        return mirrored_cycle([RUN_HALF[k] for k in ("contact", "down", "passing", "flight")])
    raise SystemExit("'run' compte 8 ou 10 frames")


def offset(origin, angle, length):
    rad = math.radians(angle)
    return origin[0] + length * math.sin(rad), origin[1] + length * math.cos(rad)


def draw_cell(size, pose, facing):
    near, far, lean, air, _ = pose
    width, height = size
    scale = min(width / 360, height / 460)
    cell = Image.new("RGB", size, "white")
    draw = ImageDraw.Draw(cell)

    def extent(leg):
        thigh, knee = leg
        return offset(offset((0, 0), thigh, LEG), thigh - knee, LEG)[1]

    ground = 420
    hip = (0, ground - max(extent(near), extent(far)) - air)

    def px(point):
        return width / 2 + point[0] * scale, (height - 460 * scale) / 2 + point[1] * scale

    def limb(points, color, thickness):
        draw.line([px(p) for p in points], fill=color, width=round(thickness * scale), joint="curve")
        radius = thickness * scale / 2
        for x, y in map(px, points):
            draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=color)

    def leg(joints, color):
        thigh, knee = joints
        knee_point = offset(hip, thigh, LEG)
        foot = offset(knee_point, thigh - knee, LEG)
        limb([hip, knee_point, foot], color, 26)
        limb([foot, (foot[0] + 34, foot[1])], color, 18)

    shoulder = offset(hip, 180 - lean, TORSO)
    head = offset(shoulder, 180 - lean, HEAD * 0.8)

    leg(far, FAR)
    limb([hip, shoulder], BODY, 62)
    leg(near, NEAR)
    x, y = px(head)
    r = HEAD * scale
    draw.ellipse((x - r, y - r, x + r, y + r), outline=BODY, width=round(10 * scale))
    draw.polygon([(x + r, y - r * 0.25), (x + r * 1.35, y), (x + r, y + r * 0.25)], fill=BODY)

    return ImageOps.mirror(cell) if facing == "left" else cell


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["approach", "run", "walk"])
    parser.add_argument("output", type=Path, nargs="?", help="PNG à créer")
    parser.add_argument("--frames", type=int)
    parser.add_argument("--facing", choices=["right", "left"], default="right")
    parser.add_argument("--columns", type=int, help="défaut : moitié du nombre de frames")
    parser.add_argument("--range", help="sous-séquence, ex. 6-10 (une seule ligne)")
    args = parser.parse_args()

    poses = build_poses(args.action, args.frames)
    if args.range:
        first, last = map(int, args.range.split("-"))
        if not 1 <= first <= last <= len(poses):
            raise SystemExit(f"--range doit rester entre 1 et {len(poses)}")
        poses = poses[first - 1 : last]
    for index, pose in enumerate(poses, 1):
        print(f"Frame {index}: {pose[4]}.")

    if args.output is None:
        return
    if args.output.exists():
        raise SystemExit(f"{args.output} existe déjà")

    columns = args.columns or (len(poses) if args.range else len(poses) // 2)
    rows = math.ceil(len(poses) / columns)
    sheet = Image.new("RGB", (1536, 1024), "white")
    for index, pose in enumerate(poses):
        column, row = index % columns, index // columns
        left, right = round(column * 1536 / columns), round((column + 1) * 1536 / columns)
        top, bottom = round(row * 1024 / rows), round((row + 1) * 1024 / rows)
        sheet.paste(draw_cell((right - left, bottom - top), pose, args.facing), (left, top))
    sheet.save(args.output)


if __name__ == "__main__":
    main()
