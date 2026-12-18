"""Negative and positive examples for the declaration-order gate."""
import unittest

from lint_gdscript import violations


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


if __name__ == "__main__":
    unittest.main()
