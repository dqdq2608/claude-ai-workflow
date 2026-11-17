#!/usr/bin/env bash
# Hidden acceptance test. Usage: check.sh <project_dir>; exit 0 = pass.
set -euo pipefail
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
cat > "$t/test_hidden.py" <<'PY'
import unittest
from stats import median
class T(unittest.TestCase):
    def test_even(self): self.assertEqual(median([4, 1, 3, 2]), 2.5)
    def test_odd(self): self.assertEqual(median([5, 1, 3]), 3)
    def test_one(self): self.assertEqual(median([7]), 7)
    def test_input_untouched(self):
        xs = [3, 1, 2, 4]; median(xs); self.assertEqual(xs, [3, 1, 2, 4])
    def test_empty(self):
        with self.assertRaises(ValueError): median([])
PY
cd "$1" && PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PWD" python3 -m unittest discover -s "$t" -p 'test_hidden.py'
