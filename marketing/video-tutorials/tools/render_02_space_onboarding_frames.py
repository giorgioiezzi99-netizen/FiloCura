from __future__ import annotations

import shutil
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[3]
OUT_DIR = ROOT / "marketing" / "video-tutorials" / "build" / "02-space-onboarding"
FRAME_DIR = OUT_DIR / "frames"

WIDTH = 1080
HEIGHT = 1920
FPS = 24
TRANSITION_SECONDS = 1.25

COLORS = {
    "paper": "#F8F3EA",
    "paper_2": "#EFE7DB",
    "ink": "#26332F",
    "muted": "#67716D",
    "teal": "#007F79",
    "teal_dark": "#005E5A",
    "teal_soft": "#DCEFEB",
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
    return t * t * t * (t * (t * 6 - 15) + 10)


def ease_out(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1 - pow(1 - t, 3)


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


def make_gradient() -> Image.Image:
    return _gradient().copy()


@lru_cache(maxsize=16)
def _contain_image(path: str, max_width: int, max_height: int) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    image.thumbnail((max_width, max_height), Image.Resampling.LANCZOS)
    return image


def contain_image(path: Path, max_size: tuple[int, int]) -> Image.Image:
    return _contain_image(str(path), max_size[0], max_size[1]).copy()


@lru_cache(maxsize=8)
def _cover_image(path: str, width: int, height: int) -> Image.Image:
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
    return _cover_image(str(path), size[0], size[1]).copy()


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


def draw_logo(base: Image.Image, alpha: float = 1.0) -> None:
    logo = contain_image(ROOT / "website" / "assets" / "filocura-logo-horizontal.png", (300, 90))
    paste_alpha(base, logo, (72, 70), alpha)


def draw_caption(base: Image.Image, title: str, body: str, progress: float) -> None:
    progress = ease_out(min(1.0, progress * 1.35))
    y = 1608 + int(12 * (1 - progress))
    layer = Image.new("RGBA", (WIDTH - 116, 230), (0, 0, 0, 0))
    shadow = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle((0, 0, layer.width, layer.height), radius=34, fill=(38, 51, 47, 38))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    paste_alpha(base, shadow, (58, y + 12), progress)

    draw = ImageDraw.Draw(layer)
    draw.rounded_rectangle((0, 0, layer.width, layer.height), radius=34, fill=(255, 249, 241, 242))
    draw.rounded_rectangle((0, 0, layer.width - 1, layer.height - 1), radius=34, outline=(227, 216, 203, 230), width=2)
    draw.text((42, 34), title, font=font(40, True), fill=COLORS["ink"])
    draw_text_block(draw, body, (42, 96), layer.width - 84, font(31), COLORS["muted"], 8)
    paste_alpha(base, layer, (58, y), progress)


def draw_step_pill(base: Image.Image, label: str) -> None:
    draw = ImageDraw.Draw(base)
    draw.rounded_rectangle((74, 180, 340, 244), radius=26, fill=COLORS["teal_soft"], outline="#B7DCD5", width=2)
    draw.text((104, 198), label, font=font(27, True), fill=COLORS["teal_dark"])


def screenshot_scene(path: Path, step: str, title: str, body: str):
    def render(local_t: float) -> Image.Image:
        base = make_gradient()

        blurred = cover_image(path, (WIDTH, HEIGHT)).filter(ImageFilter.GaussianBlur(24))
        tint = Image.new("RGBA", (WIDTH, HEIGHT), (248, 243, 234, 218))
        base = Image.alpha_composite(blurred.convert("RGBA"), tint).convert("RGB")

        draw_logo(base, 1.0)
        draw_step_pill(base, step)

        progress = ease(local_t)
        screenshot = contain_image(path, (716, 1550))
        zoom = 0.985 + progress * 0.015
        new_size = (int(screenshot.width * zoom), int(screenshot.height * zoom))
        screenshot = screenshot.resize(new_size, Image.Resampling.LANCZOS)

        shadow = Image.new("RGBA", (screenshot.width + 80, screenshot.height + 80), (0, 0, 0, 0))
        sdraw = ImageDraw.Draw(shadow)
        sdraw.rounded_rectangle((40, 40, 40 + screenshot.width, 40 + screenshot.height), radius=70, fill=(38, 51, 47, 82))
        shadow = shadow.filter(ImageFilter.GaussianBlur(22))

        x = (WIDTH - screenshot.width) // 2
        y = 265 - int(6 * progress)
        paste_alpha(base, shadow, (x - 40, y - 24), 1)
        paste_alpha(base, screenshot, (x, y), 1)

        draw_caption(base, title, body, local_t)
        return base

    return render


def scene_intro(local_t: float) -> Image.Image:
    base = cover_image(ROOT / "website" / "assets" / "hero-family.png", (WIDTH, HEIGHT))
    overlay = Image.new("RGBA", (WIDTH, HEIGHT), (38, 51, 47, 108))
    base = Image.alpha_composite(base.convert("RGBA"), overlay).convert("RGB")
    draw_logo(base, 1)
    draw = ImageDraw.Draw(base)
    slide = int(22 * (1 - ease_out(local_t)))
    draw_text_block(draw, "Spazi separati, cura più chiara", (78, 1130 + slide), 880, font(76, True), COLORS["white"], 10)
    draw_text_block(draw, "Ogni persona, casa o famiglia resta organizzata nel suo spazio.", (82, 1378 + slide), 820, font(38), "#F5EEE4", 10)
    return base


def scene_end(local_t: float) -> Image.Image:
    base = make_gradient()
    logo = contain_image(ROOT / "website" / "assets" / "filocura-logo-horizontal.png", (520, 150))
    paste_alpha(base, logo, ((WIDTH - logo.width) // 2, 430), ease(local_t))
    draw = ImageDraw.Draw(base)
    draw_text_block(draw, "Entra in FiloCura con tutto chiaro", (120, 760), 840, font(72, True), COLORS["ink"], 12)
    draw_text_block(draw, "Spazi, persone e accessi pronti prima di iniziare.", (150, 1010), 780, font(40), COLORS["teal_dark"], 10)
    draw.rounded_rectangle((250, 1252, 830, 1370), radius=38, fill=COLORS["teal"])
    draw.text((344, 1289), "Entra in FiloCura", font=font(40, True), fill=COLORS["white"])
    return base


SCENES = [
    (3.0, scene_intro),
    (
        6.0,
        screenshot_scene(
            ROOT / "space_onboarding" / "1-space.png",
            "1 di 4",
            "Ogni cura ha il suo spazio",
            "Tieni separati farmaci, visite, casa e documenti per ogni persona o famiglia.",
        ),
    ),
    (
        6.0,
        screenshot_scene(
            ROOT / "space_onboarding" / "2-space.png",
            "2 di 4",
            "Invita la tua famiglia",
            "Scegli chi partecipa e cosa può vedere o gestire in ogni spazio.",
        ),
    ),
    (
        6.0,
        screenshot_scene(
            ROOT / "space_onboarding" / "3-space.png",
            "3 di 4",
            "Passa da uno spazio all'altro",
            "Cambia gestione con un tocco, senza confondere dati e promemoria.",
        ),
    ),
    (
        6.0,
        screenshot_scene(
            ROOT / "space_onboarding" / "4-space.png",
            "4 di 4",
            "Famiglia e spazi pronti",
            "Controlla persone, accessi e gestioni attive prima di entrare.",
        ),
    ),
    (4.0, scene_end),
]


def main() -> None:
    if FRAME_DIR.exists():
        shutil.rmtree(FRAME_DIR)
    FRAME_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    transition_frames = int(TRANSITION_SECONDS * FPS)
    frame_index = 0
    for scene_index, (duration, renderer) in enumerate(SCENES):
        frame_count = max(1, int(duration * FPS))
        for i in range(frame_count):
            local_t = i / max(1, frame_count - 1)
            frame = renderer(local_t)
            if scene_index < len(SCENES) - 1 and i >= frame_count - transition_frames:
                transition_t = (i - (frame_count - transition_frames)) / max(1, transition_frames - 1)
                transition_t = ease(transition_t)
                next_renderer = SCENES[scene_index + 1][1]
                next_frame = next_renderer(min(1.0, transition_t * 0.24))
                frame = Image.blend(frame.convert("RGB"), next_frame.convert("RGB"), transition_t)
            frame.save(FRAME_DIR / f"frame_{frame_index:04d}.jpg", quality=88, optimize=True)
            frame_index += 1

    poster = Image.open(FRAME_DIR / "frame_0000.jpg")
    poster.save(OUT_DIR / "poster.jpg", quality=92, optimize=True)
    print(f"Rendered {frame_index} frames to {FRAME_DIR}")


if __name__ == "__main__":
    main()
