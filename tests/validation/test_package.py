"""Verify that packaging never overwrites an archive used by an existing reader."""

import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest
import zipfile

spec = importlib.util.spec_from_file_location("archive_builder", Path(__file__).with_name("package.py"))
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)


class ReleaseChangelog(unittest.TestCase):
    def test_exclude_template_and_preserve_release_history(self):
        separator = "-" * 99 + "\n"
        template = separator + "Version: 0.00.00\nDate: 00. 00. 0000\n  Features:\n\n"
        history = separator + "Version: 2.2.29\n  Bugfixes:\n    - Restore changelog.\n" + separator + "Version: 2.2.28\n"
        self.assertEqual(builder.release_changelog(template + history), history)
        self.assertEqual(builder.release_changelog(history), history)

    def test_reject_version_without_separator_in_history(self):
        separator = "-" * 99 + "\n"
        history = separator + "Version: 2.2.44\n  Bugfixes:\n    - Restore notes.\n"
        with self.assertRaisesRegex(ValueError, "changelog.txt:5"):
            builder.validate_changelog(history + "Version: 2.1.22\n")
        builder.validate_changelog(history + separator + "Version: 2.1.22\n")


class PublishedArchives(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="fp-immutable-archives-", dir="/private/tmp")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.archive = self.root / "version-1.zip"

    def candidate(self, name, content):
        path = self.root / name
        with zipfile.ZipFile(path, "w") as output:
            output.writestr("control.lua", content)
        return path

    def test_publish_complete_new_version(self):
        builder.publish_archive(self.candidate("candidate.zip", "original"), self.archive)
        with zipfile.ZipFile(self.archive) as reader:
            self.assertIsNone(reader.testzip())
            self.assertEqual(reader.read("control.lua"), b"original")

    def test_reuse_identical_content_without_replacing_file(self):
        builder.publish_archive(self.candidate("original.zip", "original"), self.archive)
        before = self.archive.stat()
        digest = hashlib.sha256(self.archive.read_bytes()).hexdigest()
        builder.publish_archive(self.candidate("duplicate.zip", "original"), self.archive)
        self.assertEqual(self.archive.stat().st_ino, before.st_ino)
        self.assertEqual(self.archive.stat().st_mtime_ns, before.st_mtime_ns)
        self.assertEqual(hashlib.sha256(self.archive.read_bytes()).hexdigest(), digest)

    def test_reject_changed_content_and_preserve_open_reader(self):
        builder.publish_archive(self.candidate("original.zip", "original"), self.archive)
        digest = hashlib.sha256(self.archive.read_bytes()).hexdigest()
        changed = self.candidate("changed.zip", "updated content")
        with zipfile.ZipFile(self.archive) as reader:
            with self.assertRaises(RuntimeError):
                builder.publish_archive(changed, self.archive)
            self.assertEqual(hashlib.sha256(self.archive.read_bytes()).hexdigest(), digest)
            self.assertEqual(reader.read("control.lua"), b"original")
            next_version = self.root / "version-2.zip"
            builder.publish_archive(changed, next_version)
            with zipfile.ZipFile(next_version) as updated:
                self.assertEqual(updated.read("control.lua"), b"updated content")
            self.assertEqual(reader.read("control.lua"), b"original")


if __name__ == "__main__":
    unittest.main()
