"""Install the approved launcher artwork into generated Flutter platform projects.

Run after flutter create. Requires Pillow in the build environment, not the app.
"""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image

SOURCE = Path("assets/sleep_tracker_app_icon.png")
EXPECTED = "e90c14af6c4ebcb9a154af4d3b90f5b20293ba96b0aec3e771fdd1b34a6f152d"


def load_icon():
    if hashlib.sha256(SOURCE.read_bytes()).hexdigest() != EXPECTED:
        raise ValueError("Approved launcher icon checksum mismatch")
    with Image.open(SOURCE) as image:
        if image.size != (1254, 1254) or image.mode != "RGB":
            raise ValueError("Expected approved original 1254x1254 RGB PNG")
        # Remove the painted inner square and dark border, retaining the exact artwork.
        # iOS supplies its own rounded mask. Keep the approved source unchanged.
        return image.crop((180, 180, 1074, 1074)).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)


def apply_ios(image):
    folder = Path("ios/Runner/Assets.xcassets/AppIcon.appiconset")
    manifest = json.loads((folder / "Contents.json").read_text())
    count = 0
    has_1024 = False
    for entry in manifest["images"]:
        filename = entry.get("filename")
        if not filename:
            continue
        width, height = map(float, entry["size"].split("x"))
        scale = float(entry.get("scale", "1x").removesuffix("x"))
        size = (round(width * scale), round(height * scale))
        if min(size) <= 0 or size[0] != size[1]:
            raise ValueError(f"Unexpected iOS icon size: {size}")
        image.resize(size, Image.Resampling.LANCZOS).save(folder / filename)
        has_1024 |= size == (1024, 1024)
        count += 1
    if not count or not has_1024:
        raise ValueError("Expected populated iOS icon catalog with 1024px image")
    print(f"Installed {count} iOS icon resources")


def apply_android(image):
    folder = Path("android/app/src/main/res")
    for density, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                          ("xxhdpi", 144), ("xxxhdpi", 192)):
        target = folder / f"mipmap-{density}" / "ic_launcher.png"
        if not target.is_file():
            raise FileNotFoundError(target)
        image.resize((size, size), Image.Resampling.LANCZOS).save(target)
    print("Installed five Android launcher icon resources")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("platform", choices=["ios", "android"])
    args = parser.parse_args()
    icon = load_icon()
    (apply_ios if args.platform == "ios" else apply_android)(icon)
