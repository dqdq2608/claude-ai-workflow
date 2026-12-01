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
# stub price check driven by $t/rc, $t/out, $t/err, $t/slow; records calls in $t/pcalls (default: no change)
cat > "$t/wf/bin/update-prices.sh" <<EOF
#!/usr/bin/env bash
echo x >> "$t/pcalls"
[ -e "$t/slow" ] && sleep 4
cat "$t/out" 2>/dev/null; cat "$t/err" >&2 2>/dev/null
exit \$(cat "$t/rc" 2>/dev/null || echo 0)
EOF
chmod +x "$t"/wf/bin/*.sh
export PRICE_CHECK_SYNC=1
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
# only the first Status: line (header) decides
hp="$t/hdr"; mkdir -p "$hp/docs/plans"
printf '# Plan\nPlan: ./feature-plan.md · Status: Done\n\n- task: Status: Approved\n' > "$hp/docs/plans/implementation-plan.md"
check header-done-body-approved "" "$hp" compact
printf '# Plan\nPlan: ./feature-plan.md · Status: In Progress\n' > "$hp/docs/plans/implementation-plan.md"
check header-in-progress "$plan" "$hp" compact
printf '# Plan\n**Status:** Approved\n' > "$hp/docs/plans/implementation-plan.md"
check header-bold-approved "$plan" "$hp" compact
# --- weekly price check (stub and PRICE_CHECK_SYNC are set up at the top)
pf="$HOME/.claude/logs/price-diff.txt"; mkdir -p "${pf%/*}"
: > "$t/list"
chg="Model price changes found (diff: $pf). Apply with: bin/update-prices.sh --apply"
bad="Model price check failed (details: $pf); retries daily."
age() { touch -d "$1" "$pf"; }
calls() { cat "$t/pcalls" 2>/dev/null | wc -l; }
want_calls() { [ "$(calls)" = "$2" ] || { echo "FAIL [$1] calls=$(calls) want $2"; fail=1; }; }
rm -f "$t/pcalls"
# fresh/empty -> no check, no line
: > "$pf"; check price-fresh-empty "$plan" "$p" startup; want_calls price-fresh-empty 0
# fresh non-empty -> exactly one line, no check
echo '+diff' > "$pf"; check price-fresh-diff "$plan"$'\n'"$chg" "$p" startup; want_calls price-fresh-diff 0
echo 'price check failed: boom' > "$pf"; check price-fresh-error "$plan"$'\n'"$bad" "$p" startup; want_calls price-fresh-error 0
# missing -> check runs, no change -> empty file, no line
rm -f "$pf"; check price-missing "$plan" "$p" startup; want_calls price-missing 1
[ -e "$pf" ] && [ ! -s "$pf" ] || { echo "FAIL [price-missing] file not empty"; fail=1; }
# stale (8 days) -> check runs; exit 10 -> diff, line shown
echo 10 > "$t/rc"; echo '+new price' > "$t/out"; age '8 days ago'
check price-stale-diff "$plan"$'\n'"$chg" "$p" startup; want_calls price-stale-diff 2
grep -q '^+new price' "$pf" || { echo "FAIL [price-stale-diff] file not rewritten"; fail=1; }
# 6 days old -> no check
age '6 days ago'; : > "$t/out"; check price-6d "$plan"$'\n'"$chg" "$p" startup; want_calls price-6d 2
# compact -> no check even when stale
age '8 days ago'; check price-compact "$plan"$'\n'"$chg" "$p" compact; want_calls price-compact 2
# exit 1 -> error text, failure line
echo 1 > "$t/rc"; echo 'curl: no network' > "$t/err"; : > "$t/out"; age '8 days ago'
check price-error "$plan"$'\n'"$bad" "$p" startup; want_calls price-error 3
grep -q '^price check failed: curl: no network' "$pf" || { echo "FAIL [price-error] file content"; fail=1; }
# error file: 2 days old retriggers, 12h old does not
age '2 days ago'; check price-error-2d "$plan"$'\n'"$bad" "$p" startup; want_calls price-error-2d 4
age '12 hours ago'; check price-error-12h "$plan"$'\n'"$bad" "$p" startup; want_calls price-error-12h 4
# slow check never delays the hook, and touch before spawning leaves a fresh file
unset PRICE_CHECK_SYNC; rm -f "$pf"; echo 0 > "$t/rc"; touch "$t/slow"
s=$(date +%s); check price-slow "$plan" "$p" startup; e=$(date +%s)
[ $((e - s)) -lt 2 ] || { echo "FAIL [price-slow] hook took $((e - s))s"; fail=1; }
[ -e "$pf" ] || { echo "FAIL [price-slow] file not touched"; fail=1; }
rm -f "$t/slow"
# empty stdin keeps working
out=$("$t/wf/hooks/active-plan.sh" </dev/null 2>/dev/null); [ $? = 0 ] || { echo "FAIL [empty stdin]"; fail=1; }
[ "$fail" = 0 ] && echo "all passed"; exit $fail
