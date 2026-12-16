"""Restore private snapshot files into a clean checkout, preserving existing files."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import platform
import shutil
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SNAPSHOT = ROOT / 'private_snapshot'
WINDOWS_ZIP = 'build/Ferric_Playtest_Windows.zip'
WINDOWS_MEMBERS = {
    'Ferric/Ferric.exe': 'tools/godot-4.7-windows/Godot_v4.7-stable_win64.exe',
    'Ferric/Ferric.pck': 'build/Ferric-portable.pck',
}


def assemble(group, spec, output):
    checksum = hashlib.sha256()
    for i, (name, expected) in enumerate(spec['parts'], 1):
        if name != f'{group}.zip.{i:03}':
            raise ValueError(f'Unexpected volume {name}')
        data = (SNAPSHOT / name).read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError(f'Corrupt volume {name}')
        output.write(data)
        checksum.update(data)
    if checksum.hexdigest() != spec['sha256']:
        raise ValueError(f'Archive checksum mismatch for {group}')
    output.seek(0)


def save(stream, name, mode):
    path = PurePosixPath(name)
    if path.is_absolute() or '..' in path.parts or '\\' in name or ':' in name:
        raise ValueError(f'Unsafe archive path {name}')
    dest = ROOT / path
    if any(p.is_symlink() for p in (dest, *dest.parents) if ROOT in p.parents):
        raise ValueError(f'Symlink in {name}')
    if dest.exists():
        if not dest.is_file():
            raise ValueError(f'Expected file at {name}')
        return 0
    dest.parent.mkdir(exist_ok=True, parents=True)
    # Exclusive creation protects changes made in a previous development session.
    with dest.open('xb') as out:
        try:
            shutil.copyfileobj(stream, out, 1024 * 1024)
        except BaseException:
            out.close()
            dest.unlink()
            raise
    if mode & 0o111:
        dest.chmod(0o755)
    return 1


def restore(group, spec):
    with tempfile.TemporaryFile() as raw:
        assemble(group, spec, raw)
        count = 0
        if group == 'windows':
            # The playtest ZIP contains byte-identical copies of the engine and portable PCK.
            count += save(raw, WINDOWS_ZIP, 0)
        with zipfile.ZipFile(raw) as z:
            names = WINDOWS_MEMBERS if group == 'windows' else z.namelist()
            if len(names) + int(group == 'windows') != spec['files']:
                raise ValueError(f'File count mismatch for {group}')
            for member in names:
                name = WINDOWS_MEMBERS[member] if group == 'windows' else member
                with z.open(member) as src:
                    count += save(src, name, z.getinfo(member).external_attr >> 16)
    print(f"{group}: restored {count}, preserved {spec['files'] - count}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    flags = parser.add_mutually_exclusive_group()
    flags.add_argument('--all', action='store_true', help='Include both engines, builds, screenshots and the original import cache')
    flags.add_argument('--assets-only', action='store_true', help='Restore both assets_local directories only')
    args = parser.parse_args()
    manifest = json.loads((SNAPSHOT / 'manifest.json').read_text(encoding='utf-8'))
    groups = ['runtime', 'references']
    if args.all:
        groups += ['linux', 'windows', 'builds', 'screenshots', 'cache']
    elif not args.assets_only:
        if os.name == 'nt':
            groups += ['windows', 'builds']
        elif platform.system() == 'Linux' and platform.machine() in ('x86_64', 'AMD64'):
            groups += ['linux']
    for group in groups:
        restore(group, manifest[group])


if __name__ == '__main__':
    main()
