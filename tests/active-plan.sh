#!/usr/bin/env bash
# Tests for hooks/active-plan.sh: the hook is copied into a temp workflow tree with stub bin/ scripts; never touches the real repo or HOME.
src="$(cd "$(dirname "$0")/.." && pwd)/hooks/active-plan.sh"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export HOME="$t/home"; mkdir -p "$HOME" "$t/wf/hooks" "$t/wf/bin"
cp "$src" "$t/wf/hooks/active-plan.sh"
printf '#!/usr/bin/env bash\nexit 0\n' > "$t/wf/bin/link-skills.sh"
# stub: records the call, prints $t/list (or fails when $t/fail exists)
cat > "$t/wf/bin/pr-status.sh" <<EOF
#!/usr/bin/env bash
touch "$t/called"
[ -e "$t/fail" ] && exit 1
cat "$t/list"
EOF
chmod +x "$t"/wf/bin/*.sh
p="$t/proj"; mkdir -p "$p/docs/plans"; echo 'Status: Approved' > "$p/docs/plans/implementation-plan.md"
np="$t/noplan"; mkdir -p "$np"
fail=0
plan="Active plan(s): docs/plans/implementation-plan.md. When the user says \"tiếp tục\", follow Resume in /feature-workflow for it (ask which one if several). Do not read it before that."
pr="Open PR needs attention: #7 feat/x (ci-failed). Act only if not mid-Execute and the tree is clean: follow PR follow-up in /feature-workflow."
check() { # name want_output dir source
  rm -f "$t/called"
  out=$(jq -n --arg d "$3" --arg s "$4" '{cwd:$d,source:$s}' | "$t/wf/hooks/active-plan.sh" 2>/dev/null); rc=$?
  [ "$rc" = 0 ] && [ "$out" = "$2" ] || { echo "FAIL [$1] rc=$rc"; echo "$out"; fail=1; }
}
echo '#7 feat/x ci-failed' > "$t/list"
check plan+pr "$plan"$'\n'"$pr" "$p" startup
check noplans-dir+pr "$pr" "$np" startup
echo '#7 feat/x ci-failed' > "$t/list"; : > "$t/list"
check empty-list "$plan" "$p" startup
echo '#7 feat/x ci-failed' > "$t/list"; touch "$t/fail"
check pr-status-fails "$plan" "$p" startup
rm "$t/fail"
check compact "$plan" "$p" compact
[ ! -e "$t/called" ] || { echo "FAIL [compact] pr-status was called"; fail=1; }
# empty stdin keeps working
out=$("$t/wf/hooks/active-plan.sh" </dev/null 2>/dev/null); [ $? = 0 ] || { echo "FAIL [empty stdin]"; fail=1; }
[ "$fail" = 0 ] && echo "all passed"; exit $fail
