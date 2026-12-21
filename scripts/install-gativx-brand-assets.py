#!/usr/bin/env python3
"""Install the three approved GATIVX PNG assets byte-for-byte.

Run from the repository root. All sources are read from branding/. The script
validates every source and every planned destination before changing anything.
It stages all writes, then replaces files as one rollback-capable transaction.
It never resizes, crops, re-encodes, recolours, redraws, or substitutes art.
It does not edit authentication, Supabase, HealthKit, Health Connect, or
telemetry code. The 1254x1254 master is installed as a brand image; it is NOT
misrepresented as Apple's required 1024x1024 App Store icon.
"""
from __future__ import annotations

import hashlib
import json
import os
import struct
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "branding" / "manifest.json"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
EXPECTED = {"app_icon", "day_splash", "night_splash"}


def abort(message: str) -> None:
    raise SystemExit(f"ERROR: {message}")


def read_sources():
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    assets = manifest.get("assets", {})
    if set(assets) != EXPECTED:
        abort(f"manifest must contain exactly {sorted(EXPECTED)}")
    validated = {}
    for key in sorted(EXPECTED):
        spec = assets[key]
        rel = Path(spec["source"])
        if rel.is_absolute() or ".." in rel.parts:
            abort(f"unsafe source path: {rel}")
        source = ROOT / rel
        if not source.is_file():
            abort(f"missing source: {rel.as_posix()}")
        raw = source.read_bytes()
        if len(raw) < 24 or raw[:8] != PNG_SIGNATURE or raw[12:16] != b"IHDR":
            abort(f"{rel}: invalid PNG signature/IHDR")
        width, height = struct.unpack(">II", raw[16:24])
        expected_size = (int(spec["width"]), int(spec["height"]))
        if (width, height) != expected_size:
            abort(f"{rel}: got {width}x{height}; expected {expected_size[0]}x{expected_size[1]}")
        digest = hashlib.sha256(raw).hexdigest()
        if digest != spec["sha256"].lower():
            abort(f"{rel}: SHA-256 mismatch; actual {digest}")
        validated[key] = {"raw": raw, "sha256": digest, "width": width, "height": height}
        print(f"PASS {key}: PNG {width}x{height} SHA-256 {digest}")
    return validated


def image_set(filename: str) -> bytes:
    data = {
        "images": [{"filename": filename, "idiom": "universal", "scale": "1x"}],
        "info": {"author": "xcode", "version": 1}
    }
    return (json.dumps(data, indent=2) + "\n").encode("utf-8")


def plan(validated):
    writes = {}

    # iOS: keep the 1254px master in the brand-logo image set. Do not put it
    # into AppIcon.appiconset: that catalog is declared 1024x1024 by Xcode.
    ios_assets = ROOT / "ios/GATIVX/Assets.xcassets"
    writes[ios_assets / "GATIVXLogo.imageset/gativx-master.png"] = validated["app_icon"]["raw"]
    writes[ios_assets / "GATIVXSplashDay.imageset/GATIVX_Splash_Day.png"] = validated["day_splash"]["raw"]
    writes[ios_assets / "GATIVXSplashDay.imageset/Contents.json"] = image_set("GATIVX_Splash_Day.png")
    writes[ios_assets / "GATIVXSplashNight.imageset/GATIVX_Splash_Night.png"] = validated["night_splash"]["raw"]
    writes[ios_assets / "GATIVXSplashNight.imageset/Contents.json"] = image_set("GATIVX_Splash_Night.png")

    # Android: place original bytes in the existing brand drawable directory.
    android = ROOT / "android/app/src/main/res/drawable-nodpi"
    writes[android / "gativx_logo.png"] = validated["app_icon"]["raw"]
    writes[android / "gativx_splash_day.png"] = validated["day_splash"]["raw"]
    writes[android / "gativx_splash_night.png"] = validated["night_splash"]["raw"]

    # Web Hub: replace only the current brand image references and add splash
    # art files. All expected old references are checked before staging.
    web_manifest = ROOT / "manifest.webmanifest"
    index_html = ROOT / "index.html"
    hub_html = ROOT / "web-hub.html"
    for path in (web_manifest, index_html, hub_html):
        if not path.is_file():
            abort(f"required Web Hub file missing: {path.relative_to(ROOT)}")
    wm = web_manifest.read_text(encoding="utf-8")
    ix = index_html.read_text(encoding="utf-8")
    hub = hub_html.read_text(encoding="utf-8")
    if "./gativx-logo.jpg" not in wm or "./gativx-logo.jpg" not in ix:
        abort("Web Hub JPG icon references drifted; refusing replacement")
    if 'src="gativx-logo.svg"' not in hub:
        abort("Web Hub SVG logo reference drifted; refusing replacement")
    wm = wm.replace("./gativx-logo.jpg", "./gativx-logo.png")
    wm = wm.replace('"type": "image/jpeg"', '"type": "image/png"')
    ix = ix.replace("./gativx-logo.jpg", "./gativx-logo.png")
    hub = hub.replace('src="gativx-logo.svg"', 'src="gativx-logo.png"')
    writes[web_manifest] = wm.encode("utf-8")
    writes[index_html] = ix.encode("utf-8")
    writes[hub_html] = hub.encode("utf-8")
    writes[ROOT / "gativx-logo.png"] = validated["app_icon"]["raw"]
    writes[ROOT / "gativx-splash-day.png"] = validated["day_splash"]["raw"]
    writes[ROOT / "gativx-splash-night.png"] = validated["night_splash"]["raw"]
    return writes


def commit_transaction(writes):
    staged = {}
    backups = {}
    replaced = []
    try:
        # Stage every output before replacing any destination.
        for destination, content in writes.items():
            destination.parent.mkdir(parents=True, exist_ok=True)
            if destination.exists() and destination.is_dir():
                abort(f"destination is a directory: {destination.relative_to(ROOT)}")
            fd, name = tempfile.mkstemp(prefix=".gativx-stage-", dir=str(destination.parent))
            with os.fdopen(fd, "wb") as handle:
                handle.write(content)
                handle.flush()
                os.fsync(handle.fileno())
            staged[destination] = Path(name)

        # Keep original bytes for rollback, then atomically replace each file.
        for destination in writes:
            backups[destination] = destination.read_bytes() if destination.exists() else None
        for destination, temp_path in staged.items():
            os.replace(temp_path, destination)
            replaced.append(destination)
    except Exception:
        for destination in reversed(replaced):
            old = backups[destination]
            if old is None:
                destination.unlink(missing_ok=True)
            else:
                fd, name = tempfile.mkstemp(prefix=".gativx-rollback-", dir=str(destination.parent))
                with os.fdopen(fd, "wb") as handle:
                    handle.write(old)
                    handle.flush()
                    os.fsync(handle.fileno())
                os.replace(name, destination)
        raise
    finally:
        for temp_path in staged.values():
            temp_path.unlink(missing_ok=True)


def main():
    validated = read_sources()
    writes = plan(validated)
    commit_transaction(writes)
    print("INSTALL COMPLETE — original PNG bytes copied unchanged.")
    for path in sorted(writes, key=lambda p: str(p)):
        print(f"WROTE {path.relative_to(ROOT)}")
    print("iOS AppIcon: NOT replaced; 1254x1254 does not match the catalog's declared 1024x1024 slot.")
    print("No authentication, Supabase, HealthKit, Health Connect, or telemetry code changed.")


if __name__ == "__main__":
    main()
