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

# 5. Secret scan. Token is split so this file itself does not trip gitleaks.
run 0 feat 'git push origin feat'                    # nothing new, clean
echo "token = \"gh""p_R7tKq2ZxW9mVb4NcL8yHs3JdF6gPa1Ue5Toi\"" > "$r/cfg.py"
git -C "$r" add cfg.py
run 2 feat 'git commit -m "add cfg"'                 # staged secret
git -C "$r" -c user.name=t -c user.email=t@t commit -q -m leak   # simulate a commit made outside the hook
run 2 feat 'git push origin feat'                    # unpushed commit has a secret
run 2 feat "git -C $r push -u origin feat"
git -C "$r" reset -q --hard HEAD~1
run 0 feat 'git push origin feat'
# hooks/gitleaks.toml rules: DB passwords, credential URLs, .env files; clean lookalikes pass.
p="Xk9#pL2q""Rz7vWm4!"
for line in "DB_PASS""WORD=\"$p\"" "url = \"postgres://app:$p""@db.prod:5432/app\""; do
  echo "$line" > "$r/s.py"; git -C "$r" add s.py; run 2 feat 'git commit -m x'; git -C "$r" rm -q --cached s.py
done
echo "DEBUG=true" > "$r/.env"; git -C "$r" add .env; run 2 feat 'git commit -m x'; git -C "$r" rm -q --cached .env
printf '%s\n' 'password = os.environ["DB_PASSWORD"]' 'DATABASE_URL=postgres://app:${DB_PASS}@db/app' \
  'PASSWORD_MIN_LENGTH = 12' > "$r/s.py"; cp "$r/.env" "$r/.env.example"
git -C "$r" add s.py .env.example; run 0 feat 'git commit -m x'; git -C "$r" reset -q
jq -n --arg c 'git commit -m x' --arg d "$r" '{tool_input:{command:$c},cwd:$d}' |
  PATH=/usr/bin:/bin "$BASH" "$hook" >/dev/null 2>&1
[ $? = 2 ] || { echo "FAIL: commit without gitleaks must be blocked"; fail=1; }
[ $fail = 0 ] && echo "all passed"; exit $fail
