"""Write a matugen-tinted Zen Boost for each listed site.

usage: sync.py PROFILE SITES_FILE PRIMARY_HEX TERTIARY_HEX CONTRAST DOMAIN...

SITES_FILE is optional on disk: one more hostname per line, # for comments.

The format follows ZenBoostsManager.sys.mjs and nsZenBoostsColorFilter.cpp of
Zen 1.27. Zen rewrites the file from memory, so nothing is done while it runs.
"""

import colorsys
import fcntl
import json
import math
import os
import shutil
import sys
import uuid
from pathlib import Path

import lz4.block

MAGIC = b"mozLz40\0"

# getEmptyBoostEntry() in ZenBoostsManager.sys.mjs.
DEFAULTS = {
    "boostName": "matugen",
    "brightness": 0.5,
    "fontFamily": "",
    "smartInvert": False,
    "textCaseOverride": "none",
    "sizeOverride": 1,
    "zapSelectors": [],
    "focusSelectors": [],
}

# Taken from the boost that was active on the site, so zaps and the like survive.
CARRIED = (
    "fontFamily",
    "smartInvert",
    "textCaseOverride",
    "sizeOverride",
    "zapSelectors",
    "focusSelectors",
)


def channels(hex_color):
    return [int(hex_color[i : i + 2], 16) / 255 for i in (0, 2, 4)]


def oklab_hue(hex_color):
    r, g, b = (
        c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
        for c in channels(hex_color)
    )
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    b_ = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return math.degrees(math.atan2(b_, a))


def dot(angle_deg, distance):
    """Where the editor draws a picker dot (it is offset by 100 degrees)."""
    angle = math.radians(angle_deg - 100)
    radius = 0.335 * distance
    return {"x": 0.5 + radius * math.cos(angle), "y": 0.5 + radius * math.sin(angle)}


def colours(primary, tertiary, contrast):
    """Boost settings whose two filter accents are primary and tertiary.

    Zen builds the first as hsl(dotAngleDeg, 1 - saturation, 0.1 + 0.9 *
    brightness) and rotates it in Oklab by the delta to get the second.
    """
    hue, lightness, saturation = colorsys.rgb_to_hls(*channels(primary))
    angle = hue * 360
    delta = (oklab_hue(tertiary) - oklab_hue(primary)) % 360
    return {
        "enableColorBoost": True,
        "autoTheme": False,
        "changeWasMade": True,
        "dotAngleDeg": angle,
        "dotDistance": saturation,
        "dotPos": dot(angle, saturation),
        "secondaryDotAngleDegDelta": delta,
        "secondaryDotPos": dot(angle + delta, saturation),
        "saturation": 1 - saturation,
        "brightness": min(1.0, max(0.0, (lightness - 0.1) / 0.9)),
        "contrast": contrast,
    }


def zen_running(profile):
    try:
        with open(profile / ".parentlock", "rb") as lock:
            fcntl.lockf(lock, fcntl.LOCK_SH | fcntl.LOCK_NB)
    except FileNotFoundError:
        return False
    except OSError:
        return True
    return False


def listed_in(path):
    if not path.exists():
        return []
    lines = (line.split("#")[0].strip() for line in path.read_text().splitlines())
    return [line for line in lines if line]


def main():
    profile, sites_file = Path(sys.argv[1]), Path(sys.argv[2])
    primary, tertiary, contrast = sys.argv[3], sys.argv[4], float(sys.argv[5])
    domains = list(dict.fromkeys(sys.argv[6:] + listed_in(sites_file)))

    if zen_running(profile):
        print("zen-boost-sync: Zen is running; quit it and run zen-boost-sync")
        return

    path = profile / "zen-boosts.jsonlz4"
    data = {}
    if path.exists():
        raw = path.read_bytes()
        if not raw.startswith(MAGIC):
            sys.exit(f"zen-boost-sync: {path} is not a mozlz4 file, left as is")
        data = json.loads(lz4.block.decompress(raw[len(MAGIC) :]))
    before = json.dumps(data, sort_keys=True)

    tint = colours(primary, tertiary, contrast)
    css_dir = profile / "zen-boosts"
    for domain in domains:
        site = data.setdefault(domain, {"activeBoostId": None, "boostEntries": {}})
        boost_id = str(uuid.uuid5(uuid.NAMESPACE_DNS, f"matugen.{domain}"))
        entry = site["boostEntries"].get(boost_id)

        if entry is None:
            # New: activate it once. Later runs respect the boost you picked.
            previous_id = site["activeBoostId"]
            previous = site["boostEntries"].get(previous_id, {}).get("boostData", {})
            carried = {k: previous[k] for k in CARRIED if k in previous}
            entry = {"boostData": {**DEFAULTS, **carried}}
            site["boostEntries"][boost_id] = entry
            site["activeBoostId"] = boost_id

            css = css_dir / f"{previous_id}.css"
            if css.exists():
                shutil.copyfile(css, css_dir / f"{boost_id}.css")

        entry["boostData"].update(tint)

    if json.dumps(data, sort_keys=True) == before:
        return

    backup = path.with_name(path.name + ".pre-nix")
    if path.exists() and not backup.exists():
        shutil.copy2(path, backup)

    tmp = path.with_name(path.name + ".tmp")
    tmp.write_bytes(MAGIC + lz4.block.compress(json.dumps(data).encode()))
    os.replace(tmp, path)
    print(f"zen-boost-sync: tinted {len(domains)} sites")


if __name__ == "__main__":
    main()
