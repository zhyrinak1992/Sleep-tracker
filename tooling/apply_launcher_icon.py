"""Install the approved launcher artwork into generated Flutter platform projects.

Run after flutter create. Requires Pillow in the build environment, not the app.
"""
import argparse
import hashlib
import json
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image

SOURCE = Path("assets/sleep_tracker_icon56.jpg")
EXPECTED = "93ced6116dbd88eac04260778a0f7059c6e2a662383a993784ddcbdc35cd4ff5"


def load_icon():
    if hashlib.sha256(SOURCE.read_bytes()).hexdigest() != EXPECTED:
        raise ValueError("Approved launcher icon checksum mismatch")
    with Image.open(SOURCE) as image:
        if image.size != (1024, 1024) or image.mode != "RGB":
            raise ValueError("Expected approved 1024x1024 RGB icon")
        # Uniform 12% magnification around the original center. The approved
        # background is already full-bleed; no new outline or aspect distortion.
        crop_size = 914
        margin = (1024 - crop_size) // 2
        return image.crop((margin, margin, margin + crop_size, margin + crop_size)).resize(
            (1024, 1024), Image.Resampling.LANCZOS)


def apply_ios_launch():
    # The OS launch screen is static; Flutter animates the gold bar after
    # startup. Both use the same approved full-bleed background.
    folder = Path("ios/Runner/Assets.xcassets/LaunchImage.imageset")
    manifest = json.loads((folder / "Contents.json").read_text())
    with Image.open("assets/launch_screen.webp") as image:
        for entry in manifest["images"]:
            filename = entry.get("filename")
            if filename:
                image.convert("RGB").save(folder / filename, format="PNG")
    storyboard = Path("ios/Runner/Base.lproj/LaunchScreen.storyboard")
    tree = ET.parse(storyboard)
    root = tree.getroot()
    view = root.find(".//viewController/view")
    artwork = view.find("./subviews/imageView") if view is not None else None
    if artwork is None:
        raise ValueError("Flutter launch storyboard image view missing")
    artwork.set("contentMode", "scaleAspectFill")
    artwork.set("clipsSubviews", "YES")
    artwork.set("image", "LaunchImage")
    artwork.set("translatesAutoresizingMaskIntoConstraints", "NO")
    constraints = view.find("constraints")
    if constraints is None:
        constraints = ET.SubElement(view, "constraints")
    for item in list(constraints):
        if artwork.get("id") in (item.get("firstItem"), item.get("secondItem")):
            constraints.remove(item)
    for edge in ("leading", "trailing", "top", "bottom"):
        ET.SubElement(constraints, "constraint", {
            "firstItem": artwork.get("id"), "firstAttribute": edge,
            "secondItem": view.get("id"), "secondAttribute": edge,
            "id": "ST-launch-" + edge,
        })
    tree.write(storyboard, encoding="utf-8", xml_declaration=True)
    print("Installed matching static iOS launch artwork")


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
    if args.platform == "ios":
        apply_ios_launch()
