#!/usr/bin/env bash
# Hidden acceptance test. Usage: check.sh <project_dir>; exit 0 = pass.
set -euo pipefail
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
cat > "$t/test_hidden.py" <<'PY'
import os, subprocess, sys, unittest
D = os.environ["BENCH_DIR"]
ENV = {**os.environ, "TODO_FILE": os.path.join(os.environ["BENCH_TMP"], "todo.json")}
def cli(*args):
    return subprocess.run([sys.executable, "cli.py", *args], cwd=D, env=ENV, capture_output=True, text=True)
class T(unittest.TestCase):
    def test_flow(self):
        cli("add", "write code"); cli("add", "test code")
        self.assertEqual(cli("list").stdout, "1. [ ] write code\n2. [ ] test code\n")
        self.assertEqual(cli("done", "1").returncode, 0)
        self.assertEqual(cli("list").stdout, "1. [x] write code\n2. [ ] test code\n")
        self.assertEqual(cli("list", "--pending").stdout, "2. [ ] test code\n")
        r = cli("done", "9"); self.assertEqual(r.returncode, 1); self.assertTrue(r.stderr.strip())
PY
BENCH_TMP=$t BENCH_DIR=$(cd "$1" && pwd) PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s "$t" -p 'test_hidden.py'
