"""UI-18 brand art in the Expressway style: splash pieces and app icons, built from the old files' geometry.

Run from the project folder: python tools/gen_brand.py
Reads docs/ui-redesign/old_brand/ (the art before the redesign) and writes assets/ui/brand/.
"""
import colorsys
from PIL import Image, ImageDraw, ImageFont

OLD = "docs/ui-redesign/old_brand/"
NEW = "assets/ui/brand/"
GREEN = (10, 107, 74, 255)
GREEN_LIP = (6, 63, 44, 255)
INK = (19, 22, 21, 255)
WHITE = (255, 255, 255, 255)
SHADE = (205, 214, 210, 255)
S = 3  # drawing scale: px per box unit (the box is 1024 wide, as in docs/driftline_splash_motion.js)


def bz(a, b, c, d, t):
    u = 1 - t
    return u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d


def centre_line():
    """The D's centre line, anticlockwise from the bottom left."""
    pts = [(430.0, 784.0)]
    pts += [(bz(470, 640, 742, 742, i / 60), bz(784, 784, 664, 512, i / 60)) for i in range(61)]
    pts += [(bz(742, 742, 640, 470, i / 60), bz(512, 360, 240, 240, i / 60)) for i in range(1, 61)]
    return pts


def d_outline():
    pts = [(322.0, 240.0)]
    pts += [(x, y) for x, y in reversed(centre_line()[1:])]
    pts += [(322.0, 784.0), (322.0, 240.0), (470.0, 240.0)]
    return pts


def stroke(draw, pts, width, colour, dy=0.0):
    p = [(x * S, (y + dy) * S) for x, y in pts]
    r = width * S / 2
    for (ax, ay), (bx, by) in zip(p, p[1:]):
        length = ((bx - ax) ** 2 + (by - ay) ** 2) ** 0.5
        if length == 0.0:
            continue
        nx, ny = (by - ay) / length * r, (ax - bx) / length * r
        draw.polygon([(ax + nx, ay + ny), (bx + nx, by + ny), (bx - nx, by - ny), (ax - nx, ay - ny)], fill=colour)
    for x, y in p:   # round joins and ends
        draw.ellipse([x - r, y - r, x + r, y + r], fill=colour)


def road():
    im = Image.new("RGBA", (1024 * S, 1024 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = d_outline()
    stroke(d, pts, 150, GREEN_LIP, 26)
    stroke(d, pts, 150, INK)   # no edge lines: zoomed in by the splash they would cross the text
    return im


def marks(draw, end=405.0):
    pts = centre_line()
    for off in (-34.0, 34.0):
        side, total = [], 0.0
        for i, (x, y) in enumerate(pts):
            if i:
                total += ((x - pts[i - 1][0]) ** 2 + (y - pts[i - 1][1]) ** 2) ** 0.5
            if total > end:
                break
            a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
            ax, ay = b[0] - a[0], b[1] - a[1]
            n = (ax * ax + ay * ay) ** 0.5
            side.append((x + ay / n * off, y - ax / n * off))
        stroke(draw, side, 26, WHITE)


def puff(size):
    """The smoke circle: radius 116 in a 256 image, the lower part shaded."""
    k = 8
    im = Image.new("RGBA", (256 * k, 256 * k), SHADE)
    ImageDraw.Draw(im).ellipse([12 * k, -70 * k, 244 * k, 195 * k], fill=WHITE)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).ellipse([12 * k, 12 * k, 244 * k, 244 * k], fill=255)
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out.resize((size, size), Image.LANCZOS)


def yellow_car():
    """The old cyan toy car with its body turned sign yellow."""
    im = Image.open(OLD + "splash_car.png").convert("RGBA")
    data = []
    for r, g, b, a in list(im.getdata()):
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        if 0.47 < h < 0.62 and s > 0.35 and v > 0.25:
            h = 0.128 if v > 0.75 else 0.108   # the shaded sides lean to amber, not olive
            r, g, b = (int(c * 255) for c in colorsys.hsv_to_rgb(h, min(1.0, s * 1.25), min(1.0, v * 1.07)))
        data.append((r, g, b, a))
    im.putdata(data)
    return im


def art(car):
    """The mark in box units: road, tyre lines, smoke and car."""
    im = road()
    marks(ImageDraw.Draw(im))
    for x, y, r in ((700, 770, 44), (765, 735, 56), (822, 690, 40)):
        size = int(256 * r / 116 * S)
        p = puff(size)
        im.alpha_composite(p, (int(x * S - size / 2), int(y * S - size / 2)))
    cw = 640 * S
    c = car.resize((cw, cw), Image.LANCZOS)
    im.alpha_composite(c, (int(690 * S - cw / 2), int(440 * S - cw / 2)))
    return im


def placed(mark, old_name, size):
    """The mark on a clear square, sized and placed like the mark in the old file."""
    old = Image.open(OLD + old_name).convert("RGBA")
    box = old.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    cut = mark.crop(mark.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
    cut = cut.resize((box[2] - box[0], box[3] - box[1]), Image.LANCZOS)
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    im.alpha_composite(cut, (box[0], box[1]))
    return im


def sign(mark, size):
    """A green highway sign with its white inset border, the mark on it."""
    k = 4
    im = Image.new("RGBA", (512 * k, 512 * k), GREEN)
    ImageDraw.Draw(im).rounded_rectangle([20 * k, 20 * k, 492 * k, 492 * k], radius=56 * k, outline=WHITE, width=12 * k)
    old = Image.open(OLD + "android_splash_icon_1152.png").convert("RGBA")
    box = old.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    cut = mark.crop(mark.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
    w = 372 * k
    cut = cut.resize((w, round(w * (box[3] - box[1]) / (box[2] - box[0]))), Image.LANCZOS)
    im.alpha_composite(cut, ((512 * k - cut.width) // 2, (512 * k - cut.height) // 2))
    return im.resize((size, size), Image.LANCZOS)


def wordmark():
    k = 2
    font = ImageFont.truetype("assets/fonts/Overpass-Variable.ttf", 240 * k)
    font.set_variation_by_axes([900])
    text = "DriftLine"
    gap = -8 * k
    width = sum(font.getlength(ch) + gap for ch in text)
    im = Image.new("RGBA", (int(width) + 120 * k, 360 * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for dy, colour in ((14 * k, INK), (0, WHITE)):
        x = 60.0 * k
        for ch in text:
            d.text((x, 30 * k + dy), ch, font=font, fill=colour)
            x += font.getlength(ch) + gap
    slant = 0.14
    im = im.transform(im.size, Image.AFFINE, (1, slant, -slant * im.height / 2, 0, 1, 0), Image.BICUBIC)
    im = im.crop(im.getbbox())
    w = 976
    im = im.resize((w, round(w * im.height / im.width)), Image.LANCZOS)
    out = Image.new("RGBA", (1024, 673), (0, 0, 0, 0))
    out.alpha_composite(im, ((1024 - w) // 2, (673 - im.height) // 2))
    return out


def main():
    car = yellow_car()
    car.save(NEW + "splash_car.png")
    puff(256).save(NEW + "splash_puff.png")
    road().resize((2048, 2048), Image.LANCZOS).save(NEW + "splash_road.png")
    mark = art(car)
    placed(mark, "android_splash_icon_1152.png", 1152).save(NEW + "android_splash_icon_1152.png")
    placed(mark, "launcher_adaptive_foreground_432.png", 432).save(NEW + "launcher_adaptive_foreground_432.png")
    Image.new("RGBA", (432, 432), GREEN).save(NEW + "launcher_adaptive_background_432.png")
    sign(mark, 512).save(NEW + "icon_store_512.png")
    sign(mark, 192).save(NEW + "launcher_main_192.png")
    wordmark().save(NEW + "logo_wordmark.png")


if __name__ == "__main__":
    main()
