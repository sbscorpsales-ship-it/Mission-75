#!/usr/bin/env python3
"""Install the three approved GATIVX PNG assets without transforming their bytes.

Run from the repository root only after branding/incoming contains the three
original PNG files. This script intentionally changes asset files and the
associated iOS image-set metadata only; it never edits application/auth/health
telemetry source code, project settings, or service configuration.
"""
from __future__ import annotations

import hashlib
import json
import os
import struct
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "branding" / "manifest.json"
INCOMING = ROOT / "branding" / "incoming"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def fail(message: str) -> "NoReturn":
    raise SystemExit(f"ERROR: {message}")


def load_and_validate():
    if not MANIFEST_PATH.is_file():
        fail(f"manifest missing: {MANIFEST_PATH}")
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    assets = manifest.get("assets", {})
    expected_keys = {"app_icon", "day_splash", "night_splash"}
    if set(assets) != expected_keys:
        fail(f"manifest assets must be exactly {sorted(expected_keys)}")

    validated = {}
    for key in sorted(expected_keys):
        spec = assets[key]
        filename = spec["source"]
        if Path(filename).name != filename:
            fail(f"unsafe source filename in manifest: {filename!r}")
        source = INCOMING / filename
        if not source.is_file():
            fail(f"missing source asset: {source}")
        raw = source.read_bytes()
        if not raw.startswith(PNG_SIGNATURE):
            fail(f"{filename}: bytes are not a genuine PNG (signature mismatch)")
        if len(raw) < 24 or raw[12:16] != b"IHDR":
            fail(f"{filename}: invalid or truncated PNG IHDR")
        width, height = struct.unpack(">II", raw[16:24])
        if (width, height) != (int(spec["width"]), int(spec["height"])):
            fail(
                f"{filename}: dimensions {width}x{height}; expected "
                f"{spec['width']}x{spec['height']}"
            )
        digest = hashlib.sha256(raw).hexdigest()
        if digest.lower() != str(spec["sha256"]).lower():
            fail(f"{filename}: SHA-256 mismatch: {digest}")
        validated[key] = (source, raw, digest)
    return validated


def atomic_copy(raw: bytes, destination: Path):
    destination.parent.mkdir(parents=True, exist_ok=True)
    fd, temp_name = tempfile.mkstemp(
        prefix=f".{destination.name}.", suffix=".tmp", dir=str(destination.parent)
    )
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(raw)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(temp_name, destination)
    except Exception:
        try:
            os.unlink(temp_name)
        except FileNotFoundError:
            pass
        raise


def image_set_json(filename: str) -> str:
    return json.dumps(
        {
            "images": [{"filename": filename, "idiom": "universal", "scale": "1x"}],
            "info": {"author": "xcode", "version": 1},
        },
        indent=2,
    ) + "\n"


def main():
    assets = load_and_validate()

    # Destinations are intentionally limited to brand artwork. No source code,
    # authentication, HealthKit, Health Connect, Supabase, or telemetry paths.
    targets = {
        "app_icon": [
            "ios/GATIVX/Assets.xcassets/AppIcon.appiconset/AppIcon.png",
            "android/app/src/main/res/drawable-nodpi/gativx_logo.png",
            "gativx-logo.png",
        ],
        "day_splash": [
            "ios/GATIVX/Assets.xcassets/GATIVXSplashDay.imageset/GATIVX_Splash_Day.png",
            "android/app/src/main/res/drawable-nodpi/gativx_splash_day.png",
            "gativx-splash-day.png",
        ],
        "night_splash": [
            "ios/GATIVX/Assets.xcassets/GATIVXSplashNight.imageset/GATIVX_Splash_Night.png",
            "android/app/src/main/res/drawable-nodpi/gativx_splash_night.png",
            "gativx-splash-night.png",
        ],
    }

    # Preflight all output paths before writing anything.
    destinations = []
    for key, paths in targets.items():
        for relative in paths:
            destination = ROOT / relative
            if destination.exists() and destination.is_dir():
                fail(f"destination is a directory: {relative}")
            destinations.append((key, destination))

    # Point only the existing Web Hub brand-image references at the new PNG.
    # Refuse to continue if the expected original references have drifted.
    web_manifest_path = ROOT / "manifest.webmanifest"
    index_path = ROOT / "index.html"
    hub_path = ROOT / "web-hub.html"
    for path in (web_manifest_path, index_path, hub_path):
        if not path.is_file():
            fail(f"required Web Hub branding file missing: {path.relative_to(ROOT)}")
    web_manifest = web_manifest_path.read_text(encoding="utf-8")
    index_html = index_path.read_text(encoding="utf-8")
    hub_html = hub_path.read_text(encoding="utf-8")
    if "./gativx-logo.jpg" not in web_manifest or "./gativx-logo.jpg" not in index_html:
        fail("Web Hub icon references changed; refusing an unsafe text replacement")
    if 'src="gativx-logo.svg"' not in hub_html:
        fail("Web Hub logo reference changed; refusing an unsafe text replacement")
    web_manifest = web_manifest.replace("./gativx-logo.jpg", "./gativx-logo.png")
    web_manifest = web_manifest.replace('"type": "image/jpeg"', '"type": "image/png"')
    index_html = index_html.replace("./gativx-logo.jpg", "./gativx-logo.png")
    hub_html = hub_html.replace('src="gativx-logo.svg"', 'src="gativx-logo.png"')

    # Copy original byte sequences unchanged.
    for key, destination in destinations:
        atomic_copy(assets[key][1], destination)

    # Register the two new iOS splash image sets. AppIcon and the existing
    # GATIVXLogo image set metadata are deliberately not rewritten.
    for folder, filename in (
        ("GATIVXSplashDay.imageset", "GATIVX_Splash_Day.png"),
        ("GATIVXSplashNight.imageset", "GATIVX_Splash_Night.png"),
    ):
        metadata = ROOT / "ios/GATIVX/Assets.xcassets" / folder / "Contents.json"
        metadata.parent.mkdir(parents=True, exist_ok=True)
        metadata.write_text(image_set_json(filename), encoding="utf-8")

    # Point only the existing Web Hub brand-image references at the new PNG.
    # Refuse to continue if the expected original references have drifted.
    web_manifest_path = ROOT / "manifest.webmanifest"
    index_path = ROOT / "index.html"
    hub_path = ROOT / "web-hub.html"
    for path in (web_manifest_path, index_path, hub_path):
        if not path.is_file():
            fail(f"required Web Hub branding file missing: {path.relative_to(ROOT)}")
    web_manifest = web_manifest_path.read_text(encoding="utf-8")
    index_html = index_path.read_text(encoding="utf-8")
    hub_html = hub_path.read_text(encoding="utf-8")
    if "./gativx-logo.jpg" not in web_manifest or "./gativx-logo.jpg" not in index_html:
        fail("Web Hub icon references changed; refusing an unsafe text replacement")
    if 'src="gativx-logo.svg"' not in hub_html:
        fail("Web Hub logo reference changed; refusing an unsafe text replacement")
    web_manifest = web_manifest.replace("./gativx-logo.jpg", "./gativx-logo.png")
    web_manifest = web_manifest.replace('"type": "image/jpeg"', '"type": "image/png"')
    index_html = index_html.replace("./gativx-logo.jpg", "./gativx-logo.png")
    hub_html = hub_html.replace('src="gativx-logo.svg"', 'src="gativx-logo.png"')
    web_manifest_path.write_text(web_manifest, encoding="utf-8")
    index_path.write_text(index_html, encoding="utf-8")
    hub_path.write_text(hub_html, encoding="utf-8")

    print("GATIVX branding assets installed (byte-for-byte copies):")
    for key, destination in destinations:
        print(f"  {key}: {destination.relative_to(ROOT)}")
    print("Validated SHA-256 and PNG dimensions for all three source files.")
    print("No authentication or health telemetry source files were modified.")
    print(
        "NOTE: the approved app icon is 1254x1254. Apple App Store icon "
        "validation may require a separate 1024x1024 deliverable; this script "
        "does not resize or alter the approved original."
    )


if __name__ == "__main__":
    main()
