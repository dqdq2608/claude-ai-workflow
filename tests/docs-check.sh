#!/usr/bin/env bash
# Tests for bin/docs-check.sh using throwaway repos; no network.
bin="$(cd "$(dirname "$0")/.." && pwd)/bin/docs-check.sh"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export HOME="$t/home" GIT_CONFIG_GLOBAL=/dev/null; mkdir -p "$HOME"
r="$t/repo"; fail=0
g() { git -C "$r" -c user.name=t -c user.email=t@t "$@"; }
put() { mkdir -p "$r/$(dirname "$1")"; printf '%s\n' "${2:-x}" > "$r/$1"; }
commit() { g add -A && g commit -q -m "$1"; }
# fresh repo on main with a map (src/foo, lib/*.py, x.py), roadmap (Step 1,3 open; 2 done), then branch feat
setup() {
  rm -rf "$r"; git init -q -b main "$r"
  put docs/architecture.md '| Element | Path(s) | Note |
|---|---|---|
| Foo `Foo` | `src/foo`, `x.py:12` | uses `other/thing` |
| Lib | `lib/*.py` | |

| Other | Path(s) |
|---|---|
| Later table | `never/used` |'
  put plan.md '## Build Steps
- [x] Step 2 — two
- [ ] Step 1 — one
- [ ] Step 3 — three
- [x] Step 12 — twelve
## Other
- [ ] Step 9 — not roadmap'
  put src/foo/a.py; put x.py; put lib/m.py
  commit init; g checkout -q -b feat
  plan "Done"
}
plan() { printf '# T\nPlan: ./f.md · Status: %s\n%s\nSuite: ./tests/a.sh\n' "$1" "${2:-}" > "$r/ip.md"; }
# suite <header line> [body]: Done plan with that line in place of the default Suite:
suite() { printf '# T\nPlan: ./f.md · Status: Done\n%s\n%s\n' "$1" "${2:-}" > "$r/ip.md"; }
task() { printf '### %s — x\n- owner: implementer · status: %s\n%s\n' "$1" "$2" "${3:-}"; }
# check <name> <want_exit> <want_docs-check_lines> <grep pattern on output> [args...]
check() {
  local n=$1 we=$2 wl=$3 pat=$4; shift 4
  out=$(cd "$r" && "$bin" "${P:-ip.md}" "$@" 2>&1); got=$?
  lines=$(grep -c '^docs-check:' <<<"$out")
  [ "$got" = "$we" ] && [ "$lines" = "$wl" ] && grep -q -- "$pat" <<<"$out" || { echo "FAIL [$n] exit=$got lines=$lines: $out"; fail=1; }
}

setup; plan Done "Steps: 2, 12"; check ok 0 1 'ok (steps ticked: Step 2, Step 12; next: Step 1)'
setup; plan Done; check ok-no-steps 0 1 'steps ticked: none; next: Step 1'
setup; sed -i 's/\[ \] Step/[x] Step/' "$r/plan.md"; commit r; plan Done "Steps: 1"; check roadmap-complete 0 1 'next: roadmap complete'
(cd "$r" && "$bin" >/dev/null 2>&1); [ $? = 2 ] || { echo "FAIL usage (no args)"; fail=1; }
(cd "$r" && "$bin" nope.md >/dev/null 2>&1); [ $? = 2 ] || { echo "FAIL usage (unreadable)"; fail=1; }

# fail rules, one each
setup; plan Draft; check a-status 1 1 'Status is .Draft.'
setup; put docs/architecture.md '| E | Path(s) |
|---|---|
| a | `src/foo`, `gone/dir` |'; commit m; check b-missing-path 1 1 'does not exist: gone/dir'
setup; put pkg/new.py; commit add; check c-uncovered 1 1 'not covered by code map: pkg/new.py'
setup; plan Done "Steps: 1"; check d-unticked 1 1 'Step 1 not ticked'
setup; plan Done; cp "$r/ip.md" "$r/milestone-x.md"; P=milestone-x.md check e-milestone 1 1 'no Steps: header'
setup; plan Draft "Steps: 1"; check two-problems 1 2 'Status is'
setup; plan Done "Steps: 3, 2"; check only-unticked-flagged 1 1 'Step 3 not ticked'
setup; plan Done "Steps: 1"; check step12-not-step1 1 1 'Step 1 not ticked'   # [x] Step 12 must not tick Step 1

# (f) suite header and evidence
S='Suite: ./tests/a.sh'; nohdr='plan has no usable Suite: header'
ev='- evidence: verify: ./tests/x.sh → pass; suite: ./tests/a.sh → pass'
noev='- evidence: verify: ./tests/x.sh → pass'
setup; suite 'Suite baseline: passes'; check f-no-header 1 1 "$nohdr"
setup; suite $'\n\n\n\n\n\n\n\n'"$S"; check f-header-late 1 1 "$nohdr"
setup; suite 'Suite: n/a'; check f-header-na 1 1 "$nohdr"
setup; suite 'Suite:'; check f-header-empty 1 1 "$nohdr"
setup; suite 'Suite: legacy' "$(task T1 verified "$noev")"; check f-legacy 0 1 'ok'
setup; suite "$S" "$(task T1 verified "$noev")"; check f-evidence-no-suite 1 1 'T1 verified without suite evidence'
setup; suite "$S" "$(task T1 verified)"; check f-no-evidence 1 1 'T1 verified without suite evidence'
setup; suite "$S" "$(task T1 verified "$ev")"; check f-evidence-ok 0 1 'ok'
setup; suite "$S" "$(task T1 pending; task T2 blocked "$noev")"; check f-not-verified 0 1 'ok'
setup; suite "$S" "$(task T1 verified "$ev"; task T2 verified "$noev")"; check f-names-bad-task 1 1 'T2 verified without suite evidence'
setup; suite "$S" "$(task T1 verified '- evidence: suited to the suite, pass')"; check f-suited 1 1 'T1 verified without suite evidence'
setup; suite "$S" "$(task T1 pending; printf '## Notes\n- owner: x · status: verified\n')"; check f-outside-block 0 1 'ok'

# coverage rules
setup; put src/foobar/x.py; commit add; check boundary 1 1 'src/foobar/x.py'
setup; put src/foo/deep/n.py; put lib/new.py; put src/foo.py; commit add; check covered-and-glob 1 1 'src/foo.py'
setup; put lib/new.txt; commit add; check glob-miss 1 1 'lib/new.txt'
setup; put other/thing; put never/used; commit add; check backticks-outside-column 1 2 'other/thing'
setup; put src/foo/b.py; commit add; check subpath-covered 0 1 'ok'
setup; put docs/a.txt; put tests/t.sh; put README.md; put src/deep/n.md; put top.py; put .github/ci.yml; put src/.hid; commit add
check exempt 0 1 'ok'
# rename into an uncovered dir shows as add+delete under --no-renames: flagged
setup; mkdir -p "$r/pkg"; g mv src/foo/a.py pkg/a.py; commit mv; check rename-flagged 1 1 'pkg/a.py'

# no map: note, still checked by other rules
setup; rm "$r/docs/architecture.md"; sed -i '1i x' "$r/plan.md"; commit nomap; put pkg/new.py; commit add
check no-map 0 2 'map rules skipped'
# map in plan.md when docs/architecture.md is absent
setup; g rm -q docs/architecture.md; put plan.md '## Build Steps
- [ ] Step 1 — one
| E | Path(s) |
|---|---|
| a | `src/foo` |'; commit m; put pkg/n.py; commit add; check map-in-plan 1 1 'pkg/n.py'

# base fallback: no origin/HEAD -> main; master-only repo; explicit --base
setup; put pkg/new.py; commit add; check fallback-main 1 1 'pkg/new.py'
setup; put pkg/new.py; commit add; g branch -q old main; g checkout -q -b more; put pkg/two.py; commit two
check explicit-base 1 1 'pkg/two.py' --base feat
setup; g branch -q -m main master; put pkg/new.py; commit add; check fallback-master 1 1 'pkg/new.py'
# origin/HEAD wins over main: origin/feat already has pkg/new.py, so nothing is added
setup; put pkg/new.py; commit add; g update-ref refs/remotes/origin/feat HEAD
g symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/feat; check origin-head-preferred 0 1 'ok'

# bad input must never pass silently
setup; check bad-base 2 1 "not a commit" --base origin/mian
setup; g checkout -q --orphan lone; commit lone; g checkout -q feat; plan Done; check no-merge-base 1 1 'cannot diff against base lone' --base lone
setup; plan Done "Steps: ."; check step-dot 1 1 "invalid step token.*'\.'"
setup; plan Done "Steps: *"; check step-star 1 1 "invalid step token.*'\*'"
setup; g rm -q plan.md; commit noplan; check no-roadmap 0 1 'next: no roadmap'

[ "$fail" = 0 ] && echo "docs-check tests: all passed"
exit $fail
