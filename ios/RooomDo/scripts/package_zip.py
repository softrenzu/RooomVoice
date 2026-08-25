#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import shutil
import tempfile
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT.parent / "RooomDo_iOS_1.0.0.zip"
EXCLUDED_PARTS = {"DerivedData", "build", "xcuserdata", ".DS_Store", "__pycache__"}


def source_files() -> list[Path]:
    return sorted(
        path
        for path in ROOT.rglob("*")
        if path.is_file() and not any(part in EXCLUDED_PARTS for part in path.parts)
    )


def digest(path: Path) -> str:
    hasher = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            hasher.update(chunk)
    return hasher.hexdigest()


def main() -> None:
    files = source_files()
    if OUTPUT.exists():
        OUTPUT.unlink()

    with zipfile.ZipFile(OUTPUT, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for path in files:
            archive.write(path, (Path(ROOT.name) / path.relative_to(ROOT)).as_posix())

    with tempfile.TemporaryDirectory(prefix="rooomdo_zip_verify_") as temporary:
        destination = Path(temporary)
        with zipfile.ZipFile(OUTPUT, "r") as archive:
            archive.extractall(destination)
            archived_names = sorted(name for name in archive.namelist() if not name.endswith("/"))

        expected_names = sorted((Path(ROOT.name) / path.relative_to(ROOT)).as_posix() for path in files)
        if archived_names != expected_names:
            raise RuntimeError("ZIP内のファイル名が圧縮前と一致しません")

        source_by_name = {
            (Path(ROOT.name) / path.relative_to(ROOT)).as_posix(): path
            for path in files
        }
        for archived_name in expected_names:
            path = source_by_name[archived_name]
            extracted = destination / archived_name
            if digest(path) != digest(extracted):
                raise RuntimeError(f"ZIP展開後の内容が一致しません: {archived_name}")

    print(f"ZIP検証成功: {OUTPUT.name}、{len(files)}ファイル、{OUTPUT.stat().st_size} bytes")


if __name__ == "__main__":
    main()
