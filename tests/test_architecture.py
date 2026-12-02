"""Regression tests for static AHK module dependency checks."""
import tempfile
import unittest
from pathlib import Path

from scripts.check_architecture import check


class ModuleDependenciesTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name).resolve()
        (self.root / "Lib").mkdir()
        self.write("Rabbit.ahk", "#Include <RabbitCaller>\n")
        self.write("Lib/RabbitOwner.ahk", "RabbitWork(\n    value := 0\n) {\n}\n")

    def write(self, name, source):
        (self.root / name).write_text(source, encoding="utf-8")

    def test_top_level_call_requires_a_direct_include(self):
        self.write("Lib/RabbitBridge.ahk", "#Include RabbitOwner.ahk\n")
        self.write("Lib/RabbitCaller.ahk", "#Include RabbitBridge.ahk\nrabbitwork()\n")
        _, errors = check(self.root)
        self.assertEqual(errors, ["Lib/RabbitCaller.ahk: include Lib/RabbitOwner.ahk directly for RabbitWork"])

    def test_comments_strings_and_member_names_are_not_dependencies(self):
        self.write("Lib/RabbitCaller.ahk", '/*\n#Include Missing.ahk\n*/\nobj.RabbitWork("RabbitWork") ; RabbitWork\n')
        _, errors = check(self.root)
        self.assertEqual(errors, [])

    def test_cycle_through_an_alternative_relative_path(self):
        self.write("Lib/RabbitOwner.ahk", "#Include RabbitCaller.ahk\n")
        self.write("Lib/RabbitCaller.ahk", "#Include ../Lib/RabbitOwner.ahk\n")
        _, errors = check(self.root)
        self.assertEqual(len(errors), 1)
        self.assertIn("Include cycle:", errors[0])

    def test_duplicate_owner_and_missing_file_are_both_reported(self):
        self.write("Lib/RabbitCaller.ahk", "#Include Missing.ahk\nrabbitwork() {\n}\n")
        _, errors = check(self.root)
        self.assertEqual(len(errors), 2)
        self.assertTrue(any("defined in both" in error for error in errors))
        self.assertTrue(any("missing include Missing.ahk" in error for error in errors))
