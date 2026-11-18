#!/usr/bin/env bash
# Tests for hooks/stack-change-detect.sh. Self-contained: HOME and repos are temp dirs.
root="$(cd "$(dirname "$0")/.." && pwd)"
hook="$root/hooks/stack-change-detect.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"; mkdir -p "$HOME"
fail=0

mkrepo() { # dir status files-line [task-status]
  mkdir -p "$1/docs/plans/f"; git init -q "$1"
  cat > "$1/docs/plans/f/implementation-plan.md" <<EOF
# Plan
Status: $2

### T1 — other
- owner: x · status: done
- files: [other.txt, package.json]

### T2 — work
- owner: x · status: ${4:-in_progress}
- files: [$3]
EOF
}
mkrepo "$tmp/r" Approved "package.json, services/api/Dockerfile, pyproject.toml, Cargo.toml, go.mod, composer.json"
mkrepo "$tmp/plain" Approved "Dockerfile"
mkrepo "$tmp/pend" Approved "package.json" pending
mkrepo "$tmp/done" Done ""
mkdir -p "$tmp/norepo" "$tmp/noplan"; git init -q "$tmp/noplan"

run() { # name expected-rc cwd json
  printf '%s' "$4" | "$hook" >/dev/null 2>"$tmp/err"; rc=$?
  if [ $rc = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: rc=$rc want $2"; fail=1; fi
}
file() { jq -nc --arg t "$1" --arg f "$2" --arg c "$3" '{tool_name:$t,tool_input:{file_path:$f},cwd:$c}'; }
bash_() { jq -nc --arg m "$1" --arg c "$2" '{tool_name:"Bash",tool_input:{command:$m},cwd:$c}'; }
r="$tmp/r"

# file tools
run "Edit planned package.json" 0 "$r" "$(file Edit "$r/package.json" "$r")"
run "Write unplanned Gemfile" 2 "$r" "$(file Write "$r/Gemfile" "$r")"
run "MultiEdit unplanned" 2 "$r" "$(file MultiEdit "$r/pom.xml" "$r")"
run "MultiEdit planned" 0 "$r" "$(file MultiEdit "$r/go.mod" "$r")"
run "nested Dockerfile listed" 0 "$r" "$(file Edit "$r/services/api/Dockerfile" "$r")"
run "nested Dockerfile, only root listed" 2 "$tmp/plain" "$(file Edit "$tmp/plain/services/api/Dockerfile" "$tmp/plain")"
run "root Dockerfile listed" 0 "$tmp/plain" "$(file Edit "$tmp/plain/Dockerfile" "$tmp/plain")"
run "relative path" 0 "$r" "$(file Edit "package.json" "$r")"
run "new dir nested manifest" 2 "$r" "$(file Write "$r/new/dir/package.json" "$r")"
run "listed but status pending" 2 "$tmp/pend" "$(file Edit "$tmp/pend/package.json" "$tmp/pend")"
run "package.json.bak ignored" 0 "$r" "$(file Edit "$r/package.json.bak" "$r")"
run "README.md ignored" 0 "$r" "$(file Edit "$r/README.md" "$r")"
run "Dockerfile.example ignored" 0 "$r" "$(file Edit "$r/Dockerfile.example" "$r")"
run "compose yml unplanned" 2 "$r" "$(file Edit "$r/docker-compose.prod.yaml" "$r")"
run "requirements-dev.txt unplanned" 2 "$r" "$(file Edit "$r/requirements-dev.txt" "$r")"
run "done plan: no active" 0 "$tmp/done" "$(file Edit "$tmp/done/package.json" "$tmp/done")"
run "no plan dir" 0 "$tmp/noplan" "$(file Edit "$tmp/noplan/package.json" "$tmp/noplan")"
run "not a git repo" 0 "$tmp/norepo" "$(file Edit "$tmp/norepo/package.json" "$tmp/norepo")"

# bash: file edits
run "redirect unplanned" 2 "$r" "$(bash_ 'echo {} > Gemfile' "$r")"
run "append unplanned" 2 "$r" "$(bash_ 'echo x >> pom.xml' "$r")"
run "redirect planned" 0 "$r" "$(bash_ 'echo {} > package.json' "$r")"
run "tee unplanned" 2 "$r" "$(bash_ 'echo x | tee -a Gemfile' "$r")"
run "sed -i unplanned" 2 "$r" "$(bash_ "sed -i 's/a/b/' Gemfile" "$r")"
run "sed -i planned" 0 "$r" "$(bash_ "sed -i 's/a/b/' package.json" "$r")"
run "redirect other file" 0 "$r" "$(bash_ 'echo x > notes.txt 2>&1' "$r")"
run "read manifest" 0 "$r" "$(bash_ 'cat Gemfile | grep x' "$r")"
run "commit msg mentions install" 0 "$r" "$(bash_ 'git commit -m "npm install x"' "$r")"
run "heredoc body ignored" 0 "$r" "$(bash_ $'cat <<EOF\nnpm install x\nEOF' "$r")"

# bash: package-add, unplanned (plain has no manifests but Dockerfile)
p="$tmp/plain"
for c in 'npm install x' 'npm i x' 'npm add x' 'pnpm add x' 'yarn add x' 'uv add x' 'poetry add x' 'pip install x' 'pip3 install x' \
         'python -m pip install x' 'cargo add x' 'go get x' 'composer require x' 'cd a && npm install --save-dev x'; do
  run "unplanned: $c" 2 "$p" "$(bash_ "$c" "$p")"
done
# planned ecosystems in $r
for c in 'npm install x' 'pnpm add x' 'yarn add x' 'uv add x' 'poetry add x' 'pip install x' 'python -m pip install x' \
         'cargo add x' 'go get x' 'composer require x'; do
  run "planned: $c" 0 "$r" "$(bash_ "$c" "$r")"
done
run "npm install, no package" 0 "$p" "$(bash_ 'npm install' "$p")"
run "npm install flags only" 0 "$p" "$(bash_ 'npm install --no-audit' "$p")"
run "npm ci" 0 "$p" "$(bash_ 'npm ci' "$p")"
run "pip install -r" 0 "$p" "$(bash_ 'pip install -r requirements.txt' "$p")"
run "echo mentions npm install" 0 "$p" "$(bash_ 'echo "npm install x"' "$p")"
run "npm install -g" 0 "$p" "$(bash_ 'npm install -g x' "$p")"
run "pip planned only by requirements" 2 "$tmp/plain" "$(bash_ 'pip install x' "$tmp/plain")"

# stderr message
printf '%s' "$(file Write "$r/Gemfile" "$r")" | "$hook" 2>"$tmp/err"; grep -q "^Unplanned stack change (.*Gemfile)\. Stop and report blocked" "$tmp/err" && echo "ok   message" || { echo "FAIL message"; fail=1; }

# no active plan / bad stdin
run "no active plan (cmd)" 0 "$tmp/noplan" "$(bash_ 'npm install x' "$tmp/noplan")"
run "bad stdin" 0 "$r" "not json"
run "empty stdin" 0 "$r" ""
run "other tool" 0 "$r" '{"tool_name":"Read","tool_input":{"file_path":"package.json"},"cwd":"/"}'

[ $fail = 0 ] && echo "all passed"; exit $fail
