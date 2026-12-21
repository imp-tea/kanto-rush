"""Reproduce the original 16 px white-body conversion for the walk frames."""

from PIL import Image

# Assign roles before resampling. Averages of RGB erase thin outlines and eyes.
# For Charmander the orange base becomes paper, ochres become belly highlights.
ROLES = {
    (0, 0, 0): 1,
    (79, 95, 151): 1,
    (103, 135, 175): 1,
    (159, 0, 0): 2,
    (215, 63, 0): 2,
    (167, 111, 0): 2,
    (255, 135, 95): 3,
    (255, 247, 0): 3,
    (223, 183, 0): 3,
    (191, 207, 247): 2,
    (255, 255, 255): 3,
}


def role(rgb):
    if rgb in ROLES:
        return ROLES[rgb]
    r, g, b = rgb
    light = (3 * r + 6 * g + b) / 10
    return 1 if light < 78 else 2 if light < 155 else 3


def weights(n, out):
    """Exact area contributed by each source interval to each output pixel."""
    result = []
    for i in range(out):
        a, b = i * n, (i + 1) * n
        result.append(
            [
                (p, (min(b, (p + 1) * out) - max(a, p * out)) / n)
                for p in range(a // out, (b - 1) // out + 1)
            ]
        )
    return result


def render(src):
    scale = 16 / max(21, src.width, src.height)
    dims = round(src.width * scale), round(src.height * scale)
    w, h = dims
    samples = {}
    for y, rows in enumerate(weights(src.height, h)):
        for x, cols in enumerate(weights(src.width, w)):
            mix = [0.0, 0.0, 0.0, 0.0]
            for sy, wy in rows:
                for sx, wx in cols:
                    r, g, b, a = src.getpixel((sx, sy))
                    if a:
                        mix[role((r, g, b))] += wx * wy * a / 255
            area = sum(mix)
            if area >= 0.39:
                samples[x, y] = [i / area for i in mix]
    dst = Image.new("P", dims)
    inside = {
        (x, y)
        for x, y in samples
        if all(
            (x + dx, y + dy) in samples for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]
        )
    }
    for (x, y), (_, ink, mid, white) in samples.items():
        edge = (x, y) not in inside
        if edge or ink >= 0.36:
            tone = 1
        elif white >= 0.61:
            tone = 3
        else:
            tone = 2
        dst.putpixel((x, y), tone)
    retain_eyes(src, dst, inside)
    retain_fire(src, dst, inside, samples)
    cell = Image.new("P", (16, 16))
    cell.paste(dst, ((16 - w) // 2, (16 - h) // 2))
    return cell


def retain_eyes(src, dst, inside):
    w, h = dst.size
    # Retain the dark blue pupil landmark from the Rescue Team palette.
    eyes = []
    for y in range(src.height):
        for x in range(src.width):
            if src.getpixel((x, y)) == (79, 95, 151, 255) and not any(
                abs(x - a) <= 1 and abs(y - b) <= 1 for a, b in eyes
            ):
                eyes.append((x, y))
    # Pick the closest spot with room for a light pixel between eye and contour.
    # Eyes in the front view belong to a pair. Snap both inwards together.
    pair = len(eyes) == 2 and eyes[0][1] == eyes[1][1]
    for sx, sy in eyes:
        cx = (sx + 0.5) * w / src.width - 0.5
        cy = (sy - 0.5) * h / src.height - 0.5
        if not pair:
            # Two diagonal blue pixels are one eye. Center on the lower pixel.
            for dx in (-1, 1):
                if (
                    0 <= sx + dx < src.width
                    and sy + 1 < src.height
                    and src.getpixel((sx + dx, sy + 1)) == (79, 95, 151, 255)
                ):
                    cx += dx * 0.75
                    cy += 0.4
        if pair:
            cx += 1.15 if sx == eyes[0][0] else -1.15
            cy -= 0.6

        def score(point, cx=cx, cy=cy):
            x, y = point
            distance = (x - cx) ** 2 + 2 * (y - cy) ** 2
            adjacent = sum((x + i, y) not in inside for i in [-1, 1])
            return distance + adjacent * 4.5 + ((x, y + 1) not in inside) * 3

        spots = [
            p for p in sorted(inside) if abs(p[0] - cx) <= 2 and abs(p[1] - cy) <= 1.25
        ]
        if not spots:
            continue
        x, y = min(spots, key=score)
        height = 2 if (x, y + 2) in inside and (x, y + 1) in inside else 1
        for u in range(x - 1, x + 2):
            for v in range(y - 1, y + height + 1):
                if (u, v) in inside:
                    dst.putpixel((u, v), 3)
        for v in range(y, y + height):
            dst.putpixel((x, v), 1)


def retain_fire(src, dst, inside, samples):
    w, h = dst.size
    # Preserve hot centers in the flame. The belly uses the same yellow
    # bordered by gold, so only use yellow away from gold.
    centers = set()
    for sy in range(src.height):
        for sx in range(src.width):
            if src.getpixel((sx, sy)) != (255, 247, 0, 255):
                continue
            if any(
                src.getpixel((u, v))[:3] == (223, 183, 0)
                for u in range(max(0, sx - 1), min(src.width, sx + 2))
                for v in range(max(0, sy - 1), min(src.height, sy + 2))
            ):
                continue
            x, y = int((sx + 0.5) * w / src.width), int((sy + 0.5) * h / src.height)
            centers.add((x, y))
    for x, y in centers:
        if (x, y) in inside:
            dst.putpixel((x, y), 3)
        elif (x, y) in samples and (x - 1, y) in samples and (x + 1, y) in samples:
            dst.putpixel((x, y), 2)
        for dx in (-1, 1):
            u = x + dx
            if (
                (u, y) in samples
                and (u, y) not in inside
                and (u, y) not in centers
                and (
                    samples[u, y][1] < 0.05
                    and (u, y - 1) in samples
                    and (u, y + 1) in samples
                )
            ):
                dst.putpixel((u, y), 2)
