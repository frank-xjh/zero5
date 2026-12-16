"""Read only the timing totals of the 2D door in a local BZ3J revision 0 image."""
from argparse import ArgumentParser
from hashlib import sha1
from pathlib import Path
from struct import unpack_from


def timings(path: Path) -> tuple[int, int]:
    rom = path.read_bytes()
    if sha1(rom).hexdigest() != "ff7a801776dc76e6d8c7ef73a6660ae732934a3f":
        raise ValueError("Expected the unmodified Japanese BZ3J Rev.00 image")
    # The local motion index identifies static motion 18, commands 2 and 3.
    table = unpack_from("<5I", rom, 0x5D3954)
    totals = []
    for index in (2, 3):
        start, end = [pointer - 0x08000000 for pointer in table[index:index + 2]]
        if not 0 < start < end <= len(rom) or rom[end - 1] != 255:
            raise ValueError("Invalid motion boundary")
        totals.append(sum(rom[start + 1:end - 1:2]))
    return totals[0], totals[1]


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    opening, closing = timings(parser.parse_args().image)
    print(f"BZ3J Rev.00 | 2D door: open {opening}, close {closing} motion ticks")
