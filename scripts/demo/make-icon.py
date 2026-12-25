#!/usr/bin/env python3
"""Render the plugin icon: a "kd" monogram over an orchestrator/worker/evaluator motif.

Shapes only (no fonts), so the output depends on nothing but Pillow.
"""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 512
SCALE = 4  # supersampling for smooth edges
BACKGROUND = (17, 24, 39, 255)
LETTERS = (248, 250, 252, 255)
ACCENT = (56, 189, 248, 255)


def render():
    image = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)

    def box(*xy):
        return [v * SCALE for v in xy]

    def stroke(start, end, width=48, color=LETTERS):
        draw.line(box(*start, *end), fill=color, width=width * SCALE)
        for x, y in (start, end):
            r = width / 2
            draw.ellipse(box(x - r, y - r, x + r, y + r), fill=color)

    def ring(cx, cy, r, width=48):
        outer = r + width / 2
        draw.ellipse(box(cx - outer, cy - outer, cx + outer, cy + outer),
                     outline=LETTERS, width=width * SCALE)

    draw.rounded_rectangle(box(0, 0, SIZE - 1, SIZE - 1), radius=104 * SCALE,
                           fill=BACKGROUND)

    # k
    stroke((96, 92), (96, 308))
    stroke((100, 236), (192, 168))
    stroke((132, 214), (204, 308))
    # d
    ring(326, 244, 64)
    stroke((390, 92), (390, 308))

    # orchestrator -> worker -> evaluator
    stroke((128, 410), (384, 410), width=16, color=ACCENT)
    for x in (128, 256, 384):
        draw.ellipse(box(x - 34, 376, x + 34, 444), fill=ACCENT)

    return image.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    default = Path(__file__).resolve().parents[2] / "docs/assets/kdcllc-skills-icon.png"
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=default,
                        help="output PNG (default: docs/assets/kdcllc-skills-icon.png)")
    args = parser.parse_args()
    args.out.parent.mkdir(parents=True, exist_ok=True)
    render().save(args.out, format="PNG", optimize=True)
    print(args.out)


if __name__ == "__main__":
    main()
