#!/usr/bin/env python3
"""Generate every MUKLadder icon bitmap from the two SVG layers in
assets/brand/source/ (needs `rsvg-convert` from librsvg).

    python3 scripts/generate_icons.py

Writes:
  - android/app/src/main/res/mipmap-*/ic_launcher.png      legacy icons
    (Android 7 and older; Android 8+ uses the adaptive vector icon in
    res/mipmap-anydpi-v26 and res/drawable-v26)
  - assets/brand/app_brand_mark.png                        in-app logo
  - assets/brand/play_store_icon.png                       Google Play 512 px

The vector drawables in res/drawable-v26 are written by hand from the same
SVG layers; change both together.
"""

import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets" / "brand" / "source"
RES = ROOT / "android" / "app" / "src" / "main" / "res"

LEGACY_SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def layer(name: str) -> str:
    """Inner markup of an SVG layer, comments removed."""
    text = (SOURCE / name).read_text(encoding="utf-8")
    body = re.search(r"<svg[^>]*>(.*)</svg>", text, re.S).group(1)
    return re.sub(r"<!--.*?-->", "", body, flags=re.S)


def composite(clip: str | None, inset: float = 0) -> str:
    """Background + foreground on a 108 x 108 canvas, optionally clipped
    and shrunk by [inset] units on every side (for legacy-icon margins)."""
    art = layer("icon_background.svg") + layer("icon_foreground.svg")
    if clip:
        art = f'<clipPath id="shape">{clip}</clipPath><g clip-path="url(#shape)">{art}</g>'
    if inset:
        scale = (108 - 2 * inset) / 108
        art = f'<g transform="translate({inset} {inset}) scale({scale})">{art}</g>'
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="108" height="108" '
        f'viewBox="0 0 108 108">{art}</svg>'
    )


def render(svg: str, size: int, out: pathlib.Path) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False) as handle:
        handle.write(svg)
        path = handle.name
    subprocess.run(
        ["rsvg-convert", "-w", str(size), "-h", str(size), path, "-o", str(out)],
        check=True,
    )
    pathlib.Path(path).unlink()
    print(f"  {out.relative_to(ROOT)} ({size} px)")


def main() -> None:
    if shutil.which("rsvg-convert") is None:
        sys.exit("rsvg-convert not found (brew install librsvg / apt install librsvg2-bin)")
    rounded = '<rect width="108" height="108" rx="26"/>'
    print("Generating icons:")
    # Legacy launchers draw the bitmap as is: rounded square with a small
    # margin, as Material legacy icons do.
    for density, size in LEGACY_SIZES.items():
        render(composite(rounded, inset=4), size, RES / f"mipmap-{density}" / "ic_launcher.png")
    render(composite(rounded), 1024, ROOT / "assets" / "brand" / "app_brand_mark.png")
    # Google Play applies its own mask, so the store icon is full bleed.
    render(composite(None), 512, ROOT / "assets" / "brand" / "play_store_icon.png")


if __name__ == "__main__":
    main()
