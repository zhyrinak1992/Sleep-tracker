"""Fetch pinned SIL OFL sources and produce real static UI font weights."""
import hashlib
from pathlib import Path
from urllib.parse import quote
from urllib.request import urlopen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from io import BytesIO

REF = "5026800714d07231937d92eb4cceabf06e05d74e"
BASE = f"https://raw.githubusercontent.com/google/fonts/{REF}/"
SOURCES = [
    ("notosans", "NotoSans[wdth,wght].ttf", "75575046c015ff623a848096a15779867ba71453", "NotoUi"),
    ("inter", "Inter[opsz,wght].ttf", "047c92f6e2212473dc436020afed689527076d44", "InterUi"),
    ("notoserif", "NotoSerif[wdth,wght].ttf", "7664d59c95d6c589f7b15017a218f7a42b93f86d", "NotoSerifUi"),
]
out = Path("assets/fonts/ui")
out.mkdir(parents=True, exist_ok=True)
def fetch(path):
    with urlopen(BASE + quote(path, safe="/"), timeout=90) as response:
        return response.read()
for folder, filename, expected, family in SOURCES:
    data = fetch(f"ofl/{folder}/{filename}")
    sha = hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()
    if sha != expected:
        raise ValueError(f"Font source integrity mismatch: {folder}")
    (out / f"{family}-OFL.txt").write_bytes(fetch(f"ofl/{folder}/OFL.txt"))
    for weight in (300, 400, 500, 600, 700):
        font = TTFont(BytesIO(data))
        axes = {axis.axisTag: axis.defaultValue for axis in font["fvar"].axes}
        axes["wght"] = weight
        instantiateVariableFont(font, axes, inplace=True)
        font.save(out / f"{family}-{weight}.ttf")
        font.close()
print("Prepared three approved font families (Cyrillic and Latin, five weights).")
