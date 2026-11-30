"""Install the approved launcher artwork into generated Flutter platform projects.

Run after flutter create. Requires Pillow in the build environment, not the app.
"""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageFilter, ImageDraw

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
        # Shrink the motif by 20% compared with build 37. Continue the
        # blue-violet background outward with feathered edge extension,
        # not a black frame or a new drawn icon mask.
        inner = image.crop((180, 180, 1074, 1074)).resize((820, 820), Image.Resampling.LANCZOS)
        pad = 102
        out = Image.new("RGB", (1024, 1024))
        out.paste(inner, (pad, pad))
        out.paste(inner.crop((0, 0, 1, 820)).resize((pad, 820)), (0, pad))
        out.paste(inner.crop((819, 0, 820, 820)).resize((pad, 820)), (922, pad))
        out.paste(out.crop((0, pad, 1024, pad + 1)).resize((1024, pad)), (0, 0))
        out.paste(out.crop((0, 921, 1024, 922)).resize((1024, pad)), (0, 922))
        out = out.filter(ImageFilter.GaussianBlur(24))
        mask = Image.new("L", (820, 820))
        ImageDraw.Draw(mask).rectangle((16, 16, 803, 803), fill=255)
        mask = mask.filter(ImageFilter.GaussianBlur(8))
        out.paste(inner, (pad, pad), mask)
        return out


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
