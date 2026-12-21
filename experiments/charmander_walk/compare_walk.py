"""Local previews. Only the two sprite strips supply artwork."""

import itertools

from PIL import Image, ImageDraw, ImageFont

PAPER = (237, 241, 229)
INK = (28, 49, 43)
MUTED = (69, 97, 83)
LINE = (185, 202, 182)
ACCENT = (197, 83, 39)


def label(canvas, x, y, text, size, color=INK, anchor="lm"):
    ImageDraw.Draw(canvas).text(
        (x, y), text, font=ImageFont.load_default(size=size), fill=color, anchor=anchor
    )


def sprite(canvas, atlas, row, col, x, y, zoom):
    frame = atlas.crop((16 * col, 16 * row, 16 * col + 16, 16 * row + 16))
    frame = frame.resize((16 * zoom, 16 * zoom), Image.Resampling.NEAREST)
    canvas.paste(frame, (x, y), frame)


def compare(folder, before, after, info):
    strips = []
    for source in (before, after):
        source.info["transparency"] = 0
        strips.append(source.convert("RGBA"))
    tracks = info["rows"]
    durations = tracks[0]["ticks"]
    if not all(t["ticks"] == durations for t in tracks):
        raise ValueError("Preview expects matched walk timing")
    # Round cumulative endpoints to the centiseconds supported by GIF.
    times = [
        round(sum(durations[:k]) * info["secondsPerTick"] * 100)
        for k in range(len(durations) + 1)
    ]
    frames = []
    for k in range(len(durations)):
        canvas = Image.new("RGB", (1072, 528), PAPER)
        draw = ImageDraw.Draw(canvas)
        label(canvas, 32, 40, "Charmander   /   Walk cycle", 30)
        label(canvas, 1040, 40, "16 x 16     /     3 shades", 19, MUTED, "rm")
        draw.line((32, 78, 1040, 78), LINE, 2)
        for i, title in enumerate(("Automatic", "Hand edit")):
            y = 126 + i * 196
            if i:
                draw.line((32, y - 18, 1040, y - 18), LINE, 2)
            label(canvas, 32, y + 81, title, 23, ACCENT if i else MUTED)
            for j, track in enumerate(tracks[:5]):
                x = 173 + j * 178
                if not i:
                    label(
                        canvas,
                        x + 80,
                        104,
                        track["direction"].capitalize(),
                        17,
                        MUTED,
                        "mm",
                    )
                sprite(canvas, strips[i], j, track["columns"][k], x, y, 10)
        frames.append(canvas)
    frames[0].save(
        folder / "comparison.gif",
        save_all=True,
        append_images=frames[1:],
        loop=0,
        duration=[10 * (b - a) for a, b in itertools.pairwise(times)],
        disposal=2,
        optimize=False,
    )

    page = Image.new("RGB", (1056, 1392), PAPER)
    draw = ImageDraw.Draw(page)
    for x, name in zip((360, 810), ("Automatic", "Hand edit"), strict=True):
        label(page, x, 46, name, 26, ACCENT if x == 810 else INK, "mm")
    for row, track in enumerate(tracks):
        y = 80 + row * 162
        draw.line((24, y, 1032, y), LINE, 1)
        label(page, 23, y + 81, track["direction"].capitalize(), 18, MUTED)
        for i, atlas in enumerate(strips):
            for col in range(3):
                sprite(page, atlas, row, col, 148 + 148 * col + 450 * i, y + 17, 8)
    page.save(folder / "all-poses.png")
