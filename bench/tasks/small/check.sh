#!/usr/bin/env bash
# Hidden acceptance test. Usage: check.sh <project_dir>; exit 0 = pass.
set -euo pipefail
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
cat > "$t/test_hidden.py" <<'PY'
import os, subprocess, sys, unittest
D = os.environ["BENCH_DIR"]
def run(*args, inp="a b c\nd\n"):
    return subprocess.run([sys.executable, "textstat.py", *args], cwd=D, input=inp, capture_output=True, text=True)
class T(unittest.TestCase):
    def test_default(self): self.assertEqual(run().stdout.strip(), "2")
    def test_words(self):
        r = run("--words"); self.assertEqual(r.returncode, 0); self.assertEqual(r.stdout.strip(), "4")
    def test_words_empty(self): self.assertEqual(run("--words", inp="").stdout.strip(), "0")
PY
BENCH_DIR=$(cd "$1" && pwd) PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s "$t" -p 'test_hidden.py'
