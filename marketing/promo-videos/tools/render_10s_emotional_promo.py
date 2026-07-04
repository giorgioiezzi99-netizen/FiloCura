from __future__ import annotations

import shutil
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[3]
OUT_DIR = ROOT / "marketing" / "promo-videos" / "build" / "10s-emotional"
FRAME_DIR = OUT_DIR / "frames"

WIDTH = 1080
HEIGHT = 1920
FPS = 24
TOTAL_SECONDS = 10
TOTAL_FRAMES = FPS * TOTAL_SECONDS

COLORS = {
    "paper": "#F8F3EA",
    "paper_2": "#EFE7DB",
    "cream": "#FFF9F1",
    "ink": "#20312D",
    "muted": "#66716D",
    "teal": "#007F79",
    "teal_dark": "#005E5A",
    "line": "#E3D8CB",
    "white": "#FFFFFF",
}

FONT_REGULAR = "/System/Library/Fonts/Supplemental/Arial.ttf"
FONT_BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REGULAR, size)


def ease(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * t * (t * (t * 6 - 15) + 10)


def ease_out(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1 - pow(1 - t, 3)


def clamp(value: float, start: float, end: float) -> float:
    if end == start:
        return 1.0
    return max(0.0, min(1.0, (value - start) / (end - start)))


@lru_cache(maxsize=1)
def _gradient() -> Image.Image:
    top = tuple(int(COLORS["paper"].lstrip("#")[i : i + 2], 16) for i in (0, 2, 4))
    bottom = tuple(int(COLORS["paper_2"].lstrip("#")[i : i + 2], 16) for i in (0, 2, 4))
    image = Image.new("RGB", (WIDTH, HEIGHT), COLORS["paper"])
    px = image.load()
    for y in range(HEIGHT):
        t = y / HEIGHT
        color = tuple(int(top[i] * (1 - t) + bottom[i] * t) for i in range(3))
        for x in range(WIDTH):
            px[x, y] = color
    return image


def base_background() -> Image.Image:
    return _gradient().copy()


@lru_cache(maxsize=8)
def _contain_image(path: str, max_width: int, max_height: int) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    image.thumbnail((max_width, max_height), Image.Resampling.LANCZOS)
    return image


def contain_image(path: Path, size: tuple[int, int]) -> Image.Image:
    return _contain_image(str(path), size[0], size[1]).copy()


@lru_cache(maxsize=8)
def _screen(path: str) -> Image.Image:
    return Image.open(path).convert("RGBA")


def paste_alpha(base: Image.Image, overlay: Image.Image, xy: tuple[int, int], alpha: float = 1.0) -> None:
    overlay = overlay.convert("RGBA")
    if alpha < 1.0:
        overlay = overlay.copy()
        a = overlay.getchannel("A").point(lambda p: int(p * alpha))
        overlay.putalpha(a)
    base.paste(overlay, xy, overlay)


def draw_text_block(
    draw: ImageDraw.ImageDraw,
    text: str,
    xy: tuple[int, int],
    max_width: int,
    text_font: ImageFont.FreeTypeFont,
    fill: str,
    line_spacing: int = 10,
) -> int:
    words = text.split()
    lines: list[str] = []
    current = ""
    for word in words:
        candidate = word if not current else f"{current} {word}"
        if draw.textbbox((0, 0), candidate, font=text_font)[2] <= max_width:
            current = candidate
        else:
            if current:
                lines.append(current)
            current = word
    if current:
        lines.append(current)

    x, y = xy
    for line in lines:
        draw.text((x, y), line, font=text_font, fill=fill)
        bbox = draw.textbbox((x, y), line, font=text_font)
        y += bbox[3] - bbox[1] + line_spacing
    return y


def text_size(draw: ImageDraw.ImageDraw, text: str, text_font: ImageFont.FreeTypeFont) -> tuple[int, int]:
    box = draw.textbbox((0, 0), text, font=text_font)
    return box[2] - box[0], box[3] - box[1]


def draw_logo(base: Image.Image, x: int, y: int, max_width: int, alpha: float = 1.0) -> None:
    logo = contain_image(ROOT / "website" / "assets" / "filocura-logo-horizontal.png", (max_width, 120))
    paste_alpha(base, logo, (x, y), alpha)


def draw_soft_glow(base: Image.Image, x: int, y: int, radius: int, color: tuple[int, int, int], alpha: int) -> None:
    layer = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=(*color, alpha))
    layer = layer.filter(ImageFilter.GaussianBlur(radius // 2))
    base.alpha_composite(layer)


def draw_app_capture(base: Image.Image, t: float, alpha: float) -> None:
    capture_path = OUT_DIR / "simulator-capture.png"
    image = _screen(str(capture_path))

    visible_w = 560
    visible_h = int(visible_w * image.height / image.width)
    progress = ease(clamp(t, 2.4, 7.4))
    scale = 0.982 + progress * 0.018
    screenshot = image.resize((int(visible_w * scale), int(visible_h * scale)), Image.Resampling.LANCZOS)

    shadow = Image.new("RGBA", (screenshot.width + 110, screenshot.height + 110), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle(
        (55, 55, 55 + screenshot.width, 55 + screenshot.height),
        radius=92,
        fill=(32, 49, 45, int(72 * alpha)),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))

    x = (WIDTH - screenshot.width) // 2
    y = 330 - int(10 * progress)
    paste_alpha(base, shadow, (x - 55, y - 42), alpha)
    paste_alpha(base, screenshot, (x, y), alpha)


def draw_intro(base: Image.Image, t: float) -> None:
    draw = ImageDraw.Draw(base)
    fade_in = ease_out(clamp(t, 0.0, 0.9))
    fade_out = 1 - ease(clamp(t, 2.15, 3.05))
    alpha = fade_in * fade_out
    if alpha <= 0:
        return

    draw_logo(base, 78, 96, 292, alpha)
    text_layer = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    ldraw = ImageDraw.Draw(text_layer)
    y_offset = int(16 * (1 - ease_out(clamp(t, 0.0, 1.2))))
    draw_text_block(
        ldraw,
        "Prendersi cura è più semplice, insieme.",
        (78, 710 + y_offset),
        850,
        font(74, True),
        COLORS["ink"],
        12,
    )
    draw_text_block(
        ldraw,
        "Un unico spazio per coordinare la cura di famiglia.",
        (82, 965 + y_offset),
        800,
        font(36),
        COLORS["muted"],
        10,
    )
    paste_alpha(base, text_layer, (0, 0), alpha)


def draw_mid_caption(base: Image.Image, t: float) -> None:
    fade_in = ease_out(clamp(t, 3.0, 4.0))
    fade_out = 1 - ease(clamp(t, 7.2, 8.2))
    alpha = fade_in * fade_out
    if alpha <= 0:
        return

    layer = Image.new("RGBA", (WIDTH - 104, 214), (0, 0, 0, 0))
    shadow = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle((0, 0, layer.width, layer.height), radius=38, fill=(32, 49, 45, 38))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    y = 1586
    paste_alpha(base, shadow, (52, y + 12), alpha)

    ldraw = ImageDraw.Draw(layer)
    ldraw.rounded_rectangle((0, 0, layer.width, layer.height), radius=38, fill=(255, 249, 241, 244))
    ldraw.rounded_rectangle((0, 0, layer.width - 1, layer.height - 1), radius=38, outline=(227, 216, 203, 230), width=2)
    draw_text_block(
        ldraw,
        "Farmaci, visite e famiglia in un unico posto.",
        (44, 46),
        layer.width - 88,
        font(43, True),
        COLORS["ink"],
        8,
    )
    paste_alpha(base, layer, (52, y), alpha)


def draw_end_card(base: Image.Image, t: float) -> None:
    alpha = ease_out(clamp(t, 7.7, 8.55))
    if alpha <= 0:
        return

    veil = Image.new("RGBA", (WIDTH, HEIGHT), (248, 243, 234, int(238 * alpha)))
    base.alpha_composite(veil)

    draw_logo(base, 290, 520, 500, alpha)
    layer = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    draw_text_block(
        draw,
        "La cura di famiglia, finalmente coordinata.",
        (134, 785),
        820,
        font(58, True),
        COLORS["ink"],
        12,
    )

    button_alpha = int(255 * alpha)
    draw.rounded_rectangle((254, 1134, 826, 1248), radius=38, fill=(0, 127, 121, button_alpha))
    label = "Scopri FiloCura"
    label_font = font(38, True)
    label_w, label_h = text_size(draw, label, label_font)
    draw.text((540 - label_w // 2, 1169), label, font=label_font, fill=(255, 255, 255, button_alpha))
    paste_alpha(base, layer, (0, 0), alpha)


def render_frame(frame_index: int) -> Image.Image:
    t = frame_index / FPS
    base = base_background().convert("RGBA")
    draw_soft_glow(base, 930, 270, 390, (0, 127, 121), 42)
    draw_soft_glow(base, 140, 1510, 430, (217, 139, 115), 28)

    app_alpha = ease_out(clamp(t, 2.55, 3.35)) * (1 - 0.55 * ease(clamp(t, 7.7, 8.55)))
    if app_alpha > 0:
        draw_app_capture(base, t, app_alpha)

    draw_intro(base, t)
    draw_mid_caption(base, t)
    draw_end_card(base, t)
    return base.convert("RGB")


def main() -> None:
    if FRAME_DIR.exists():
        shutil.rmtree(FRAME_DIR)
    FRAME_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for frame_index in range(TOTAL_FRAMES):
        frame = render_frame(frame_index)
        frame.save(FRAME_DIR / f"frame_{frame_index:04d}.jpg", quality=90, optimize=True)

    poster = Image.open(FRAME_DIR / "frame_0048.jpg")
    poster.save(OUT_DIR / "poster.jpg", quality=92, optimize=True)
    print(f"Rendered {TOTAL_FRAMES} frames to {FRAME_DIR}")


if __name__ == "__main__":
    main()
