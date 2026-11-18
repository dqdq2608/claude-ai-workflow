#!/usr/bin/env bash
# Tests for hooks/git-guard.sh using a throwaway repo; never touches the real repo or HOME.
hook="$(cd "$(dirname "$0")/.." && pwd)/hooks/git-guard.sh"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export HOME="$t/home" GIT_CONFIG_GLOBAL=/dev/null; mkdir -p "$HOME"
r="$t/repo"; git init -q -b main "$r"
git -C "$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$r" branch feat
fail=0
run() { # expected_exit branch command
  git -C "$r" checkout -q "$2"
  jq -n --arg c "$3" --arg d "$r" '{tool_input:{command:$c},cwd:$d}' | "$BASH" "$hook" >/dev/null 2>&1
  got=$?
  [ "$got" = "$1" ] || { echo "FAIL (want $1, got $got) [$2]: $3"; fail=1; }
}
for c in 'git add -A' 'git add --all' 'git add -u' 'git add .' 'git commit -a -m x' 'git commit -am x' \
  'git commit --all' "git -C $r add -A" 'cd x && git add -A'; do run 2 feat "$c"; done
for c in 'git add -- a b' 'git add a.sh' 'git add ./a.sh' 'git add .gitignore' 'git add src/.hidden' 'git add src/' \
  'git commit -m "add -A later"' $'git commit -F - <<EOF\ngit add .\nEOF' 'git commit --amend' \
  'git commit --allow-empty -m x' 'git commit --author="a <b>" -m x' 'git stash -a' 'git push origin feat'; do run 0 feat "$c"; done
run 2 main 'git push origin main'; run 2 feat 'git push origin main'; run 2 main 'git merge feat'
run 2 feat 'gh pr merge 1'; run 0 feat 'git push -u origin feat'
run 0 feat 'gh pr create --title x'   # no origin remote: nothing to compare

# 4. gh pr create vs origin/<base>
o="$t/origin.git"; git init -q --bare -b main "$o"; git -C "$r" remote add origin "$o"
git -C "$r" push -q origin main feat
run 0 feat 'gh pr create --title x'; run 0 feat 'gh pr create --base main'
c="$t/clone"; git clone -q "$o" "$c"
git -C "$c" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "main moved"; git -C "$c" push -q origin main
run 2 feat 'gh pr create --title x'; run 2 feat 'gh pr create -B main'; run 2 feat 'gh pr create --base=main'
run 0 feat 'gh pr create --base other'   # base absent on origin: not checked
run 0 feat 'gh pr list'
git -C "$r" checkout -q feat && git -C "$r" rebase -q origin/main
run 0 feat 'gh pr create --title x'
[ $fail = 0 ] && echo "all passed"; exit $fail
