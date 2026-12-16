"""Build a ready-to-play Windows ZIP without private local reference art."""
from pathlib import Path
from subprocess import run
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "build" / "Ferric_Playtest_Windows.zip"
ENGINE = ROOT / "tools/godot-4.7-windows/Godot_v4.7-stable_win64.exe"


def package():
    run([ROOT / "tools/build_playtest.sh", "portable"], check=True)
    temporary = TARGET.with_suffix(".partial")
    with ZipFile(temporary, "w", compression=ZIP_DEFLATED, compresslevel=3) as bundle:
        bundle.write(ENGINE, "Ferric/Ferric.exe")
        bundle.write(ROOT / "build/Ferric-portable.pck", "Ferric/Ferric.pck")
        bundle.writestr("Ferric/Play.bat", (
            '@echo off\r\npushd "%~dp0" || exit /b 1\r\n'
            'start "Ferric" ".\\Ferric.exe" --main-pack "Ferric.pck" --log-file "game.log"\r\n'
            'popd\r\n'
        ))
    with ZipFile(temporary) as check:
        if check.testzip():
            raise RuntimeError("Invalid playtest package")
    temporary.replace(TARGET)
    print(TARGET, TARGET.stat().st_size)


if __name__ == "__main__":
    package()
