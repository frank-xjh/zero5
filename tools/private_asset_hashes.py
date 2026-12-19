"""Emit nonempty private asset fingerprints for the temporary portable PCK check."""
from hashlib import sha256
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
# Godot's remap section can have a plain path or platform-specific variants.
IMPORT = re.compile(r'^path(?:\.[\w.]+)?="res://\.godot/imported/([^/"]+)"', re.M)


def private_files(root):
    project = root / "prototype"
    for folder in (root / "assets_local", project / "assets_local"):
        for path in folder.rglob("*"):
            if path.is_symlink() or not path.is_file():
                continue
            yield path
            if path.suffix == ".import":
                for name in IMPORT.findall(path.read_text(encoding="utf-8")):
                    target = project / ".godot" / "imported" / name
                    if target.is_file() and not target.is_symlink():
                        yield target


def private_hashes(root):
    for path in private_files(root):
        if path.stat().st_size:
            yield sha256(path.read_bytes()).hexdigest()


if __name__ == "__main__":
    for digest in private_hashes(ROOT):
        print(digest)
