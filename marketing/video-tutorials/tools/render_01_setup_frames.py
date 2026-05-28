from __future__ import annotations

import math
import shutil
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[3]
OUT_DIR = ROOT / "marketing" / "video-tutorials" / "build" / "01-setup-iniziale"
FRAME_DIR = OUT_DIR / "frames"

WIDTH = 1080
HEIGHT = 1920
FPS = 24
TRANSITION_SECONDS = 0.7

COLORS = {
    "paper": "#F8F3EA",
    "paper_2": "#F0E8DC",
    "ink": "#26332F",
    "muted": "#67716D",
    "green": "#5F8F77",
    "green_dark": "#315C49",
    "green_soft": "#DDECE3",
    "coral": "#D98B73",
    "cream": "#FFF9F1",
    "white": "#FFFFFF",
    "line": "#E3D8CB",
}

FONT_REGULAR = "/System/Library/Fonts/Supplemental/Arial.ttf"
FONT_BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REGULAR, size)


def ease(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1 - pow(1 - t, 3)


def rounded_mask(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle((0, 0, size[0], size[1]), radius=radius, fill=255)
    return mask


@lru_cache(maxsize=16)
def _cover_image_cached(path: str, width: int, height: int) -> Image.Image:
    image = Image.open(path).convert("RGB")
    image_ratio = image.width / image.height
    target_ratio = width / height
    if image_ratio > target_ratio:
        new_height = height
        new_width = int(new_height * image_ratio)
    else:
        new_width = width
        new_height = int(new_width / image_ratio)
    image = image.resize((new_width, new_height), Image.Resampling.LANCZOS)
    left = (new_width - width) // 2
    top = (new_height - height) // 2
    return image.crop((left, top, left + width, top + height))


def cover_image(path: Path, size: tuple[int, int]) -> Image.Image:
    return _cover_image_cached(str(path), size[0], size[1]).copy()


@lru_cache(maxsize=16)
def _contain_image_cached(path: str, max_width: int, max_height: int) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    image.thumbnail((max_width, max_height), Image.Resampling.LANCZOS)
    return image


def contain_image(path: Path, max_size: tuple[int, int]) -> Image.Image:
    return _contain_image_cached(str(path), max_size[0], max_size[1]).copy()


def paste_alpha(base: Image.Image, overlay: Image.Image, xy: tuple[int, int], alpha: float = 1.0) -> None:
    if alpha < 1:
        overlay = overlay.copy()
        if overlay.mode != "RGBA":
            overlay = overlay.convert("RGBA")
        a = overlay.getchannel("A").point(lambda p: int(p * alpha))
        overlay.putalpha(a)
    base.paste(overlay, xy, overlay if overlay.mode == "RGBA" else None)


def draw_text_block(
    draw: ImageDraw.ImageDraw,
    text: str,
    xy: tuple[int, int],
    max_width: int,
    text_font: ImageFont.FreeTypeFont,
    fill: str,
    line_spacing: int = 12,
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


@lru_cache(maxsize=1)
def _make_gradient_cached() -> Image.Image:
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


def make_gradient() -> Image.Image:
    return _make_gradient_cached().copy()


def draw_top_brand(base: Image.Image, alpha: float = 1.0) -> None:
    logo = contain_image(ROOT / "website" / "assets" / "filocura-logo-horizontal.png", (300, 90))
    paste_alpha(base, logo, (72, 76), alpha)


def draw_bottom_caption(base: Image.Image, text: str, progress: float = 1.0) -> None:
    draw = ImageDraw.Draw(base)
    box_h = 250
    y = HEIGHT - box_h - 70
    alpha = int(255 * progress)
    layer = Image.new("RGBA", (WIDTH - 120, box_h), (255, 249, 241, alpha))
    shadow = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle((0, 0, layer.width, layer.height), radius=38, fill=(36, 47, 43, int(30 * progress)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    paste_alpha(base, shadow, (60, y + 12), 1)
    ldraw = ImageDraw.Draw(layer)
    ldraw.rounded_rectangle((0, 0, layer.width, layer.height), radius=38, fill=(255, 249, 241, alpha))
    ldraw.rounded_rectangle((0, 0, layer.width - 1, layer.height - 1), radius=38, outline=(227, 216, 203, alpha), width=2)
    paste_alpha(base, layer, (60, y), 1)
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, text, (105, y + 60), WIDTH - 210, font(54, True), COLORS["ink"], 10)


@lru_cache(maxsize=8)
def _phone_layer(screen_path: str, width: int) -> Image.Image:
    screen = Image.open(screen_path).convert("RGB")
    phone_w = width
    phone_h = int(width * 2.18)
    screen_w = int(phone_w * 0.89)
    screen_h = int(screen_w * screen.height / screen.width)
    if screen_h > int(phone_h * 0.9):
        screen_h = int(phone_h * 0.9)
        screen_w = int(screen_h * screen.width / screen.height)
    screen = screen.resize((screen_w, screen_h), Image.Resampling.LANCZOS).convert("RGBA")

    phone = Image.new("RGBA", (phone_w + 80, phone_h + 80), (0, 0, 0, 0))
    pdraw = ImageDraw.Draw(phone)
    shadow = Image.new("RGBA", phone.size, (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle((40, 40, 40 + phone_w, 40 + phone_h), radius=70, fill=(30, 42, 38, 70))
    shadow = shadow.filter(ImageFilter.GaussianBlur(24))
    phone.alpha_composite(shadow)
    pdraw.rounded_rectangle((40, 40, 40 + phone_w, 40 + phone_h), radius=70, fill=(31, 39, 36, 255))
    pdraw.rounded_rectangle((54, 54, 40 + phone_w - 14, 40 + phone_h - 14), radius=58, fill=(248, 243, 234, 255))

    sx = 40 + (phone_w - screen_w) // 2
    sy = 40 + 48
    mask = rounded_mask((screen_w, screen_h), 42)
    phone.paste(screen, (sx, sy), mask)
    pdraw.rounded_rectangle((sx, sy, sx + screen_w, sy + screen_h), radius=42, outline=(220, 213, 203, 255), width=2)
    return phone


def draw_phone(base: Image.Image, screen_path: Path, center: tuple[int, int], width: int, alpha: float = 1.0) -> None:
    phone = _phone_layer(str(screen_path), width)

    x = center[0] - phone.width // 2
    y = center[1] - phone.height // 2
    paste_alpha(base, phone, (x, y), alpha)


def draw_icon_pill(draw: ImageDraw.ImageDraw, x: int, y: int, label: str, color: str) -> None:
    draw.rounded_rectangle((x, y, x + 410, y + 96), radius=30, fill=COLORS["cream"], outline=COLORS["line"], width=2)
    draw.ellipse((x + 26, y + 24, x + 74, y + 72), fill=color)
    draw.text((x + 96, y + 28), label, font=font(34, True), fill=COLORS["ink"])


def scene_intro(local_t: float) -> Image.Image:
    base = cover_image(ROOT / "website" / "assets" / "hero-family.png", (WIDTH, HEIGHT))
    overlay = Image.new("RGBA", (WIDTH, HEIGHT), (42, 52, 45, 80))
    base = Image.alpha_composite(base.convert("RGBA"), overlay).convert("RGB")
    draw_top_brand(base, 1)
    slide = int(34 * (1 - ease(local_t)))
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, "La cura ha tante cose da ricordare.", (78, 1180 + slide), 860, font(76, True), COLORS["white"], 12)
    draw_text_block(draw, "FiloCura aiuta la famiglia a partire con ordine.", (82, 1390 + slide), 780, font(38), "#F5EEE4", 10)
    return base


def scene_open(local_t: float) -> Image.Image:
    base = make_gradient()
    draw_top_brand(base, 1)
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, "Apri FiloCura", (88, 255), 780, font(80, True), COLORS["ink"], 12)
    draw_text_block(draw, "Un posto semplice da cui partire.", (92, 460), 760, font(42), COLORS["muted"], 10)
    draw_phone(base, ROOT / "website" / "assets" / "app-screens" / "oggi.jpg", (WIDTH // 2, 1150), 470, ease(local_t))
    return base


def scene_create(local_t: float) -> Image.Image:
    base = make_gradient()
    draw_top_brand(base, 1)
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, "Crea lo spazio di cura", (88, 220), 820, font(74, True), COLORS["ink"], 12)
    draw_text_block(draw, "Dedicalo alla persona che stai seguendo.", (92, 410), 790, font(40), COLORS["muted"], 10)

    card = Image.new("RGBA", (860, 760), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(card)
    cdraw.rounded_rectangle((0, 0, 860, 760), radius=42, fill=COLORS["cream"], outline=COLORS["line"], width=2)
    cdraw.text((62, 70), "Nuovo spazio", font=font(48, True), fill=COLORS["ink"])
    cdraw.text((62, 154), "Persona assistita", font=font(30), fill=COLORS["muted"])
    cdraw.rounded_rectangle((62, 214, 798, 328), radius=28, fill=COLORS["white"], outline=COLORS["line"], width=2)
    cdraw.text((96, 248), "Maria", font=font(42, True), fill=COLORS["ink"])
    cdraw.text((62, 390), "Cosa vuoi tenere in ordine?", font=font(34, True), fill=COLORS["ink"])
    draw_icon_pill(cdraw, 62, 455, "Farmaci", COLORS["green"])
    draw_icon_pill(cdraw, 62, 570, "Agenda", COLORS["coral"])
    cdraw.rounded_rectangle((500, 570, 798, 666), radius=30, fill=COLORS["green"], outline=COLORS["green"], width=2)
    cdraw.text((562, 596), "Continua", font=font(34, True), fill=COLORS["white"])
    y = 640 - int(20 * ease(local_t))
    paste_alpha(base, card, (110, y), 1)
    return base


def scene_details(local_t: float) -> Image.Image:
    base = make_gradient()
    draw_top_brand(base, 1)
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, "Aggiungi le informazioni principali", (88, 220), 840, font(67, True), COLORS["ink"], 10)
    draw_text_block(draw, "Nome, riferimenti e note utili restano nello stesso posto.", (92, 460), 830, font(40), COLORS["muted"], 10)

    card = Image.new("RGBA", (860, 850), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(card)
    cdraw.rounded_rectangle((0, 0, 860, 850), radius=42, fill=COLORS["cream"], outline=COLORS["line"], width=2)
    items = [
        ("Nome", "Maria"),
        ("Contatto di riferimento", "Famiglia"),
        ("Note utili", "Da aggiornare insieme"),
    ]
    y = 72
    for label, value in items:
        cdraw.text((62, y), label, font=font(30), fill=COLORS["muted"])
        cdraw.rounded_rectangle((62, y + 52, 798, y + 164), radius=28, fill=COLORS["white"], outline=COLORS["line"], width=2)
        cdraw.text((96, y + 85), value, font=font(40, True), fill=COLORS["ink"])
        y += 230
    cdraw.rounded_rectangle((62, 720, 798, 792), radius=28, fill=COLORS["green_soft"])
    cdraw.text((94, 739), "Privato e condiviso solo con chi inviti", font=font(29, True), fill=COLORS["green_dark"])
    paste_alpha(base, card, (110, 680 - int(16 * ease(local_t))), 1)
    return base


def scene_sections(local_t: float) -> Image.Image:
    base = make_gradient()
    draw_top_brand(base, 1)
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, "Scegli cosa tenere in ordine", (88, 225), 820, font(72, True), COLORS["ink"], 10)
    draw_text_block(draw, "Farmaci, visite, documenti, spese e note.", (92, 430), 780, font(42), COLORS["muted"], 10)
    labels = [
        ("Farmaci", COLORS["green"]),
        ("Agenda", COLORS["coral"]),
        ("Fascicolo", "#7598B2"),
        ("Spese", "#D6A95E"),
        ("Diario", "#9074A8"),
        ("Membri", "#70886E"),
    ]
    start_y = 710
    for idx, (label, color) in enumerate(labels):
        row = idx // 2
        col = idx % 2
        x = 84 + col * 456
        y = start_y + row * 150 + int(24 * (1 - ease(min(1, local_t * 1.5 - idx * 0.08))))
        draw.rounded_rectangle((x, y, x + 410, y + 112), radius=32, fill=COLORS["cream"], outline=COLORS["line"], width=2)
        draw.ellipse((x + 28, y + 28, x + 84, y + 84), fill=color)
        draw.text((x + 110, y + 36), label, font=font(36, True), fill=COLORS["ink"])
    draw_bottom_caption(base, "Un unico spazio per coordinarsi ogni giorno.", ease(local_t))
    return base


def scene_home(local_t: float) -> Image.Image:
    base = make_gradient()
    draw_top_brand(base, 1)
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, "Tutto in un unico spazio", (88, 220), 820, font(76, True), COLORS["ink"], 10)
    draw_text_block(draw, "La famiglia vede cosa serve e cosa è già stato fatto.", (92, 430), 810, font(40), COLORS["muted"], 10)
    draw_phone(base, ROOT / "website" / "assets" / "app-screens" / "oggi.jpg", (WIDTH // 2, 1170), 500, ease(local_t))
    return base


def scene_clarity(local_t: float) -> Image.Image:
    base = make_gradient()
    draw_top_brand(base, 1)
    draw_phone(base, ROOT / "website" / "assets" / "app-screens" / "agenda.jpg", (WIDTH // 2, 1040), 470, 0.95)
    draw_bottom_caption(base, "Meno messaggi dispersi. Più chiarezza per tutti.", ease(local_t))
    return base


def scene_end(local_t: float) -> Image.Image:
    base = make_gradient()
    logo = contain_image(ROOT / "website" / "assets" / "filocura-logo-horizontal.png", (520, 150))
    paste_alpha(base, logo, ((WIDTH - logo.width) // 2, 430), ease(local_t))
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, "Crea il tuo primo spazio di cura", (120, 760), 840, font(74, True), COLORS["ink"], 12)
    draw_text_block(draw, "La cura di famiglia, finalmente coordinata.", (150, 1000), 780, font(42), COLORS["green_dark"], 10)
    draw.rounded_rectangle((245, 1250, 835, 1368), radius=38, fill=COLORS["green"])
    draw.text((333, 1287), "Inizia con FiloCura", font=font(40, True), fill=COLORS["white"])
    return base


SCENES = [
    (3.0, scene_intro),
    (3.0, scene_open),
    (4.0, scene_create),
    (5.0, scene_details),
    (6.0, scene_sections),
    (6.0, scene_home),
    (5.0, scene_clarity),
    (3.0, scene_end),
]


def main() -> None:
    if FRAME_DIR.exists():
        shutil.rmtree(FRAME_DIR)
    FRAME_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    frame_index = 0
    transition_frames = int(TRANSITION_SECONDS * FPS)
    for scene_index, (duration, renderer) in enumerate(SCENES):
        frame_count = max(1, int(duration * FPS))
        for i in range(frame_count):
            local_t = i / max(1, frame_count - 1)
            frame = renderer(local_t)
            if scene_index < len(SCENES) - 1 and i >= frame_count - transition_frames:
                transition_t = (i - (frame_count - transition_frames)) / max(1, transition_frames - 1)
                transition_t = ease(transition_t)
                next_renderer = SCENES[scene_index + 1][1]
                next_frame = next_renderer(min(1.0, transition_t * 0.18))
                frame = Image.blend(frame.convert("RGB"), next_frame.convert("RGB"), transition_t)
            frame.save(FRAME_DIR / f"frame_{frame_index:04d}.jpg", quality=88, optimize=True)
            frame_index += 1

    poster = Image.open(FRAME_DIR / "frame_0000.jpg")
    poster.save(OUT_DIR / "poster.jpg", quality=92, optimize=True)
    print(f"Rendered {frame_index} frames to {FRAME_DIR}")


if __name__ == "__main__":
    main()
