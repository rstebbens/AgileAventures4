"""Negative and positive examples for the declaration-order gate."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from lint_gdscript import architecture, naming_violations, reuse_prompts, violations


class DeclarationOrderTests(unittest.TestCase):
    def check(self, source, expected):
        self.assertEqual(list(violations(source)), expected)

    def test_all_class_declarations_before_methods(self):
        self.check(
            'extends Node\nsignal changed\nconst LIMIT = 1\nenum Kind {A, B}\n'
            '@export var value = 1\n@onready var child = $Child\n'
            'static var count = 0\nfunc run():\n\tvar local = 2\n', []
        )

    def test_late_declarations(self):
        self.check(
            'extends Node\nfunc run():\n\tpass\nvar late = 0\n'
            '@export var shown = 0\n@onready var node = $Child\n'
            'static var count = 0\nconst LIMIT = 1\nsignal changed\n'
            'enum Kind {A, B}\nclass Inner:\n\tvar ok = 0\n',
            [4, 5, 6, 7, 8, 9, 10, 11]
        )

    def test_annotated_and_static_methods(self):
        self.check(
            '@rpc("any_peer") func run():\n\tpass\nvar late = 0\n', [3]
        )
        self.check(
            'static func run():\n\tpass\n@export_range(\n\t0, 10\n) var late = 1\n', [3]
        )
        self.check(
            'func run():\n\tpass\n@export\nvar late = 1\n', [4]
        )

    def test_strings_comments_and_function_locals(self):
        self.check(
            'var example = """\nfunc fake():\nvar fake = 0\n"""\n'
            '# func fake():\nvar label = "func text # here"\n'
            'func run():\n\tvar local = 2\n\tvar note = """\n'
            'var fake = 0\n"""\n\tif local:\n\t\tvar other = 3\n', []
        )

    def test_nested_class_has_its_own_order(self):
        self.check(
            'class Inner:\n\tvar first = 1\n\tfunc run():\n\t\tvar local = 2\n'
            '\tvar late = 3\nvar outer = 4\nfunc run():\n\tpass\nvar late = 5\n',
            [5, 9]
        )

    def test_multiline_declaration_and_property_accessors(self):
        self.check(
            'var choices = [\n\t"one",\n\t"two"\n]\n'
            'var item: int:\n\tget:\n\t\treturn 1\nvar other = 0\n'
            'func run():\n\tpass\n', []
        )

    def test_lambda_is_not_a_class_method(self):
        self.check('var callback = func():\n\tpass\nvar count = 0\nfunc run():\n\tpass\n', [])


class NamingTests(unittest.TestCase):
    def test_ambiguous_locals(self):
        source = "var lines = []\nfunc run():\n\tvar found = false\n\tif true:\n\t\tvar lines = []\n\tvar matched_actor = null\n"
        self.assertEqual([n for n, _ in naming_violations(source)], [3, 5])

    def test_nested_classes_and_comments(self):
        source = 'class Inner:\n\tvar lines = []\n\tfunc run():\n\t\tvar found = null\n\t\tvar spoken_lines = ["var lines"] # var found\n'
        self.assertEqual([n for n, _ in naming_violations(source)], [4])

    def test_suppression_is_not_a_fix(self):
        source = '@warning_ignore("shadowed_variable")\nfunc run():\n\tpass\n'
        self.assertEqual([n for n, _ in naming_violations(source)], [1])


class CompilationGateTests(unittest.TestCase):
    def run_gate(self, git_script, *, actions=False, workspace_matches=True):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            (root / "tools").mkdir()
            (root / "bin").mkdir()
            shutil.copyfile(Path(__file__).with_name("check_gdscript.sh"),
                            root / "tools/check_gdscript.sh")
            for name, body in {
                "git": git_script,
                "godot": 'echo "GDScript compilation: 1 scripts, 0 failures."',
            }.items():
                executable = root / "bin" / name
                executable.write_text("#!/usr/bin/env bash\nset -eu\n" + body + "\n")
                executable.chmod(0o755)
            env = os.environ.copy()
            env.update(PATH=str(root / "bin") + os.pathsep + env["PATH"],
                       GITHUB_ACTIONS="true" if actions else "false",
                       GITHUB_WORKSPACE=str(root if workspace_matches else root / "tools"))
            return subprocess.run(["bash", str(root / "tools/check_gdscript.sh")],
                                  env=env, capture_output=True, text=True)

    def test_valid_manifest_compiles_without_trust_override(self):
        for actions in (False, True):
            with self.subTest(actions=actions):
                result = self.run_gate(
                    '[[ "$1" == "ls-files" ]]\nprintf "example.gd\\0"',
                    actions=actions)
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_manifest_failure_is_not_retried_with_trust_override(self):
        result = self.run_gate('[[ "$1" == "ls-files" ]]\nexit 128',
                               actions=True)
        self.assertEqual(result.returncode, 128)
        self.assertNotIn("GDScript compilation:", result.stdout)

    def test_partial_manifest_with_git_failure_cannot_pass(self):
        result = self.run_gate('printf "example.gd\\0"\nexit 128')
        self.assertEqual(result.returncode, 128)
        self.assertNotIn("GDScript compilation:", result.stdout)

    def test_empty_manifest_cannot_pass(self):
        result = self.run_gate("exit 0")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("No GDScript paths found", result.stderr)


class ArchitectureTests(unittest.TestCase):
    def test_clock(self):
        for path in ["controllers/test.gd", "debug/world.gd", "scenes/game_state.gd", "scenes/state/production_state.gd"]:
            self.assertEqual(len(list(architecture(path, "func skip():\n    state.elapsed_days += 1"))), 1)
        for path, source in [
            ("tests/a.gd", "state.elapsed_days = 7"),
            ("controllers/a.gd", 'if state.elapsed_days == 7: # elapsed_days = 5\n    print("elapsed_days += 2")'),
            ("scenes/state/production_state.gd", "var elapsed_days := 0\nfunc complete_qa():\n    elapsed_days += 1"),
        ]:
            self.assertFalse(list(architecture(path, source)))

    def test_coordinator(self):
        path = "scenes/diorama.gd"
        self.assertFalse(list(architecture(path, 'chapter_03.setup(self)\n# state.sales_commitment')))
        self.assertEqual(list(architecture(path, "if state.returns_report_handed_over:"))[0][0], "error")

    def test_advisories(self):
        notes = list(architecture("a.gd", "func f():\n    if x:\n        if y:\n            return", 2, 2, 1))
        self.assertEqual([n[0] for n in notes], ["review"] * 3)
        sources = {f"controllers/{i}.gd": "    game.refresh_interactions()\n" * 4 for i in range(3)}
        self.assertEqual(len(list(reuse_prompts(sources))), 1)


if __name__ == "__main__":
    unittest.main()
