from __future__ import annotations

import shutil
from functools import lru_cache
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[3]
OUT_DIR = ROOT / "marketing" / "video-tutorials" / "build" / "02-space-onboarding-screenshots-only"
FRAME_DIR = OUT_DIR / "frames"

WIDTH = 1080
HEIGHT = 1920
FPS = 24
TRANSITION_SECONDS = 1.15
SCREEN_SECONDS = 4.6

SCREENSHOTS = [
    ROOT / "space_onboarding" / "1-space.png",
    ROOT / "space_onboarding" / "2-space.png",
    ROOT / "space_onboarding" / "3-space.png",
    ROOT / "space_onboarding" / "4-space.png",
]


def ease(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * t * (t * (t * 6 - 15) + 10)


@lru_cache(maxsize=8)
def _load(path: str) -> Image.Image:
    return Image.open(path).convert("RGB")


def screenshot_frame(path: Path, local_t: float) -> Image.Image:
    image = _load(str(path))
    canvas = Image.new("RGB", (WIDTH, HEIGHT), "white")

    base_scale = min(WIDTH / image.width, HEIGHT / image.height)
    # Very small zoom keeps the frame alive while still being screenshot-only.
    scale = base_scale * (0.992 + ease(local_t) * 0.008)
    size = (int(image.width * scale), int(image.height * scale))
    rendered = image.resize(size, Image.Resampling.LANCZOS)

    x = (WIDTH - rendered.width) // 2
    y = (HEIGHT - rendered.height) // 2
    canvas.paste(rendered, (x, y))
    return canvas


def main() -> None:
    if FRAME_DIR.exists():
        shutil.rmtree(FRAME_DIR)
    FRAME_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    transition_frames = int(TRANSITION_SECONDS * FPS)
    frame_count = int(SCREEN_SECONDS * FPS)
    frame_index = 0

    for index, path in enumerate(SCREENSHOTS):
        for i in range(frame_count):
            local_t = i / max(1, frame_count - 1)
            frame = screenshot_frame(path, local_t)

            if index < len(SCREENSHOTS) - 1 and i >= frame_count - transition_frames:
                transition_t = (i - (frame_count - transition_frames)) / max(1, transition_frames - 1)
                transition_t = ease(transition_t)
                next_frame = screenshot_frame(SCREENSHOTS[index + 1], min(1.0, transition_t * 0.18))
                frame = Image.blend(frame, next_frame, transition_t)

            frame.save(FRAME_DIR / f"frame_{frame_index:04d}.jpg", quality=90, optimize=True)
            frame_index += 1

    poster = Image.open(FRAME_DIR / "frame_0000.jpg")
    poster.save(OUT_DIR / "poster.jpg", quality=92, optimize=True)
    print(f"Rendered {frame_index} frames to {FRAME_DIR}")


if __name__ == "__main__":
    main()

