from pathlib import Path
import runpy
import tempfile
import time
import unittest

script = runpy.run_path(str(Path(__file__).with_name("clean-codex-staging.py")))


class CleanupTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name).resolve()
        self.root = self.home / ".codex/.tmp/bundled-marketplaces"
        self.stage = self.root / "openai-bundled.staging-12345678-1234-1234-1234-123456789abc"
        self.plugins = self.stage / "plugins"
        self.plugins.mkdir(parents=True)
        self.file = self.plugins / "example"
        self.file.write_text("test")
        self.future = time.time() + script["RETENTION"] + 60

    def prune(self, apply=True):
        return script["cleanup"](self.home, apply, self.future)

    def test_readonly_and_dry_run(self):
        self.plugins.chmod(0o555)
        self.stage.chmod(0o555)
        self.assertEqual(self.prune(False), 1)
        self.assertEqual(self.plugins.stat().st_mode & 0o777, 0o555)
        self.assertEqual(self.prune(), 1)
        self.assertFalse(self.stage.exists())
        self.assertEqual(self.prune(), 0)

    def test_age_and_descendants(self):
        self.assertEqual(script["cleanup"](self.home, True), 0)
        import os
        os.utime(self.file, (self.future, self.future))
        self.assertEqual(self.prune(), 0)

    def test_busy(self):
        with self.file.open():
            self.assertEqual(self.prune(), 0)
        self.assertEqual(self.prune(), 1)

    def test_links(self):
        link = self.plugins / "link"
        link.symlink_to(self.home)
        self.assertEqual(self.prune(), 0)
        link.unlink()
        link.hardlink_to(self.file)
        self.assertEqual(self.prune(), 0)

    def test_unexpected_contents_and_names(self):
        extra = self.stage / "extra"
        extra.touch()
        self.assertEqual(self.prune(), 0)
        extra.unlink()
        self.stage.rename(self.root / "openai-bundled")
        self.assertEqual(self.prune(), 0)

    def test_redirected_root(self):
        moved = self.root.rename(self.home / "elsewhere")
        self.root.symlink_to(moved)
        self.assertEqual(self.prune(), 0)


if __name__ == "__main__":
    unittest.main()
