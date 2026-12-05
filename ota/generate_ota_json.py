#!/usr/bin/env python3
"""Generate LineageOS 24.0 (API v2) OTA JSON from a built OTA zip."""

import hashlib
import json
import os
import re
import sys
import zipfile


def parse_metadata(zip_path: str) -> dict:
    with zipfile.ZipFile(zip_path, "r") as zf:
        raw = zf.read("META-INF/com/android/metadata").decode("utf-8")
    meta = {}
    for line in raw.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            meta[k.strip()] = v.strip()
    return meta


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    if len(sys.argv) < 3:
        print(f"Usage: {sys.argv[0]} <ota.zip> <download_url> [output_json]")
        sys.exit(1)

    zip_path = sys.argv[1]
    download_url = sys.argv[2]
    out_path = sys.argv[3] if len(sys.argv) > 3 else os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "tank.json"
    )

    filename = os.path.basename(zip_path)
    meta = parse_metadata(zip_path)
    size = os.path.getsize(zip_path)
    digest = sha256_file(zip_path)

    m = re.match(r"lineage-([0-9.]+)-\d+-([A-Za-z]+)-", filename)
    version = m.group(1) if m else "24.0"
    build_type = m.group(2).lower() if m else "unofficial"

    entry = [
        {
            "datetime": int(meta["post-timestamp"]),
            "type": build_type,
            "version": version,
            "files": [
                {
                    "filename": filename,
                    "os_patch_level": meta.get("post-security-patch-level", ""),
                    "os_sdk_level": int(meta.get("post-sdk-level", "37")),
                    "ota_property_files": meta.get("ota-property-files", ""),
                    "sha256": digest,
                    "size": size,
                    "url": download_url,
                }
            ],
        }
    ]

    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(entry, f, indent=2)
        f.write("\n")

    print(f"Wrote {out_path} ({filename}, sha256={digest[:16]}..., size={size})")


if __name__ == "__main__":
    main()
