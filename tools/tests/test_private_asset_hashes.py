from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from tools.private_asset_hashes import private_hashes


class PrivateAssetHashesTest(unittest.TestCase):
    def test_private_roots_and_referenced_imports_only(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            project = root / "prototype"
            cache = project / ".godot/imported"
            private = project / "assets_local/nested"
            for path in (root / "assets_local", cache, private):
                path.mkdir(parents=True)
            (root / "assets_local/ref.txt").write_bytes(b"reference")
            (private / "test.png").write_bytes(b"source")
            (private / "blank.txt").touch()
            metadata = (b'[remap]\npath="res://.godot/imported/test.ctex"\n'
                        b'path.s3tc="res://.godot/imported/test.s3tc.ctex"\n')
            (private / "test.png.import").write_bytes(metadata)
            (cache / "test.ctex").write_bytes(b"imported")
            (cache / "test.s3tc.ctex").write_bytes(b"variant")
            (cache / "public.ctex").write_bytes(b"public")
            expected = [b"reference", b"source", metadata, b"imported", b"variant"]
            self.assertCountEqual(private_hashes(root), [sha256(b).hexdigest() for b in expected])
