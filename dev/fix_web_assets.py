"""Restores the web asset bundle that `flutter build web` leaves empty on this machine.

Flutter 3.47 creates `build/web/assets/...` directories but copies no files into
them, so the engine never finds `FontManifest.json` and every Material icon in the
app renders as a tofu box. This script rebuilds the bundle by hand:

  * copies the MaterialIcons font out of the Flutter SDK cache
  * copies the project's declared asset folders
  * writes `FontManifest.json`
  * writes `AssetManifest.bin.json` (base64 of the StandardMessageCodec map the
    web engine reads) and the plain `AssetManifest.json` fallback

Run it right after `flutter build web`:

    python dev/fix_web_assets.py
"""

from __future__ import annotations

import base64
import json
import os
import shutil
import struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(ROOT, "build", "web")
BUNDLE = os.path.join(WEB, "assets")
FLUTTER_ROOT = os.environ.get("FLUTTER_ROOT", r"C:\Users\D\flutter")

# Pubspec-declared asset folders: source folder -> folder inside the bundle.
ASSET_DIRS = [
    (os.path.join(ROOT, "assets", "icons"), "assets/icons"),
    (os.path.join(ROOT, "assets", "html"), "assets/html"),
]

# The Cupertino icon font ships inside the cupertino_icons package. The engine
# asks for it as "packages/cupertino_icons/CupertinoIcons", so it has to sit in
# the bundle under that path or every Cupertino glyph renders as a tofu box.
def _find_cupertino_font():
    roots = [
        os.path.join(os.environ.get("LOCALAPPDATA", ""), "Pub", "Cache", "hosted", "pub.dev"),
        os.path.join(os.path.expanduser("~"), "AppData", "Local", "Pub", "Cache", "hosted", "pub.dev"),
    ]
    for root in roots:
        if not os.path.isdir(root):
            continue
        for name in sorted(os.listdir(root), reverse=True):
            if not name.startswith("cupertino_icons-"):
                continue
            candidate = os.path.join(root, name, "assets", "CupertinoIcons.ttf")
            if os.path.isfile(candidate):
                return candidate
    return None


# The icon font and the fallback face the engine wants when a glyph is unknown.
FONTS = [
    (
        os.path.join(FLUTTER_ROOT, "bin", "cache", "artifacts", "material_fonts", "MaterialIcons-Regular.otf"),
        "fonts/MaterialIcons-Regular.otf",
        "MaterialIcons",
    ),
    (
        os.path.join(FLUTTER_ROOT, "engine", "src", "flutter", "txt", "third_party", "fonts", "Roboto-Regular.ttf"),
        "fonts/fallback/Roboto-Regular.ttf",
        "Roboto",
    ),
]

_cupertino = _find_cupertino_font()
if _cupertino:
    FONTS.append((
        _cupertino,
        "packages/cupertino_icons/assets/CupertinoIcons.ttf",
        "packages/cupertino_icons/CupertinoIcons",
    ))
else:
    print("skip CupertinoIcons: no cupertino_icons package found in the pub cache")


# --- StandardMessageCodec (Flutter's binary encoding) ------------------------


def _size(value: int) -> bytes:
    if value < 254:
        return bytes([value])
    if value <= 0xFFFF:
        return b"\xfe" + struct.pack(">H", value)
    return b"\xff" + struct.pack(">I", value)


def _string(value: str) -> bytes:
    raw = value.encode("utf-8")
    return b"\x07" + _size(len(raw)) + raw


def _codec_map(entries: dict[str, list[str]]) -> bytes:
    out = bytearray(b"\x0d")  # _valueMap
    out += _size(len(entries))
    for key, variants in entries.items():
        out += _string(key)
        out += b"\x0c"  # _valueList
        out += _size(len(variants))
        for variant in variants:
            out += _string(variant)
    return bytes(out)


# --- Bundle ------------------------------------------------------------------


def copy_tree(src: str, dst: str, manifest: dict[str, list[str]]) -> None:
    if not os.path.isdir(src):
        return
    for base, _dirs, files in os.walk(src):
        for name in files:
            source = os.path.join(base, name)
            relative = os.path.relpath(source, src).replace(os.sep, "/")
            target = os.path.join(dst, relative.replace("/", os.sep))
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.copyfile(source, target)
            key = f"{os.path.relpath(dst, BUNDLE).replace(os.sep, '/')}/{relative}"
            manifest.setdefault(key, []).append(key)


def main() -> None:
    if not os.path.isdir(WEB):
        raise SystemExit(f"no web build at {WEB} - run `flutter build web` first")

    manifest: dict[str, list[str]] = {}
    font_manifest = []

    for src, bundle_folder in ASSET_DIRS:
        dst = os.path.join(BUNDLE, bundle_folder.replace("/", os.sep))
        copy_tree(src, dst, manifest)

    for source, bundle_path, family in FONTS:
        if not os.path.isfile(source):
            print(f"skip {family}: {source} not found")
            continue
        target = os.path.join(BUNDLE, bundle_path.replace("/", os.sep))
        os.makedirs(os.path.dirname(target), exist_ok=True)
        shutil.copyfile(source, target)
        manifest[bundle_path] = [bundle_path]
        font_manifest.append({"family": family, "fonts": [{"asset": bundle_path}]})

    os.makedirs(BUNDLE, exist_ok=True)
    with open(os.path.join(BUNDLE, "FontManifest.json"), "w", encoding="utf-8") as fh:
        json.dump(font_manifest, fh)

    encoded = base64.b64encode(_codec_map(manifest)).decode("ascii")
    with open(os.path.join(BUNDLE, "AssetManifest.bin.json"), "w", encoding="utf-8") as fh:
        fh.write(json.dumps(encoded))
    with open(os.path.join(BUNDLE, "AssetManifest.json"), "w", encoding="utf-8") as fh:
        json.dump({key: variants[0] for key, variants in manifest.items()}, fh)

    print(f"asset bundle restored: {len(manifest)} entries, {len(font_manifest)} font families")


if __name__ == "__main__":
    main()
