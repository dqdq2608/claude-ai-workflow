#!/usr/bin/env bash
# Tests for bin/link-skills.sh with a throwaway HOME; never touches the real ~/.claude.
script="$(cd "$(dirname "$0")/.." && pwd)/bin/link-skills.sh"
src="$(cd "$(dirname "$0")/.." && pwd)/skills"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export HOME="$t"; dst="$HOME/.claude/skills"; mkdir -p "$dst/own" "$t/other"
ln -s "$t/other" "$dst/foreign"
ln -s "$src/no-such-skill" "$dst/gone"
ln -s "$t/missing" "$dst/foreign-dangling"
mkdir "$dst/cost-review"   # a real dir with a repo skill's name
fail=0
ok() { eval "$1" || { echo "FAIL: $1"; fail=1; }; }
out=$("$BASH" "$script")
ok '[ "$(readlink -f "$dst/feature-workflow")" = "$src/feature-workflow" ]'
ok '[ "$(readlink -f "$dst/cost-estimate")" = "$src/cost-estimate" ]'
ok '[ -d "$dst/cost-review" ] && [ ! -L "$dst/cost-review" ]'
ok 'grep -q "^skip: .*cost-review exists" <<<"$out"'
ok '[ "$(readlink "$dst/foreign")" = "$t/other" ]'
ok '[ ! -L "$dst/gone" ] && grep -q "^removed: gone" <<<"$out"'
ok '[ -L "$dst/foreign-dangling" ]'
ok '[ -d "$dst/own" ]'
out2=$("$BASH" "$script")
ok '! grep -q "^linked\|^removed" <<<"$out2"'
[ $fail = 0 ] && echo "all passed"; exit $fail
