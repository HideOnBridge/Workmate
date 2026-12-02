#!/usr/bin/env python3
"""Install an explicitly supplied, verified starter gallery into a staged bundle."""

import hashlib
import json
from pathlib import Path
import shutil
import sys
from urllib.parse import urlsplit


def copy_gallery(pack: Path, destination: Path) -> None:
    manifest = pack / "StarterGallery.json"
    rows = json.loads(manifest.read_text(encoding="utf-8"))
    if not isinstance(rows, list) or len(rows) != 600:
        raise ValueError("The starter gallery must contain exactly 600 images.")

    files = []
    hashes = set()
    for index, row in enumerate(rows, 1):
        filename = f"starter-{index:03}.jpg"
        if row.get("filename") != filename:
            raise ValueError(f"Expected {filename} at position {index}.")
        if not all(isinstance(row.get(key), str) and row[key].strip()
                   for key in ("title", "author", "license", "source")):
            raise ValueError(f"Missing metadata for {filename}.")
        source = urlsplit(row["source"])
        if source.scheme != "https" or not source.hostname or type(row.get("chineseFashion")) is not bool:
            raise ValueError(f"Invalid source metadata for {filename}.")
        path = pack / filename
        if path.is_symlink() or not path.is_file():
            raise ValueError(f"Missing regular image file: {filename}.")
        data = path.read_bytes()
        digest = hashlib.sha256(data).hexdigest()
        if not data.startswith(b"\xff\xd8\xff") or digest != row.get("sha256") or digest in hashes:
            raise ValueError(f"Corrupt or duplicate image: {filename}.")
        hashes.add(digest)
        files.append(path)

    destination.mkdir(parents=True, exist_ok=True)
    for path in files:
        shutil.copyfile(path, destination / path.name)
    shutil.copyfile(manifest, destination / manifest.name)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(f"Usage: {sys.argv[0]} pack-directory bundled-gallery-directory")
    try:
        copy_gallery(Path(sys.argv[1]), Path(sys.argv[2]))
    except (OSError, ValueError, AttributeError, KeyError) as error:
        sys.exit(str(error))
