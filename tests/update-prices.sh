#!/usr/bin/env bash
# Tests for bin/update-prices.sh. No network: PRICES_URL=file://..., HOME and prices file are temp.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=$((fail + 1)); }
eq() { [ "$2" = "$3" ] && ok "$1" || bad "$1: wanted '$2', got '$3'"; }
export HOME="$tmp/h"; mkdir -p "$HOME/.claude/logs"
S="$root/bin/update-prices.sh"
sha() { cksum < "$1"; }

# Trimmed copy of the real table (prices match the seed in lib/prices.json).
HDR='| Model | Base input tokens | 5m cache writes | 1h cache writes | Cache hits and refreshes | Output tokens |
| :---- | :---- | :---- | :---- | :---- | :---- |'
ROWS='| Claude Fable 5.2 | $8 / MTok | $10 / MTok | $16 / MTok | $0.20 / MTok<sup>1</sup> | $40 / MTok |
| Claude Mythos 5.2 ([limited availability](https://support.claude.com/en/articles/14604842)) | $8 / MTok | $10 / MTok | $16 / MTok | $0.20 / MTok<sup>1</sup> | $40 / MTok |
| Claude Opus 5.5 | $4 / MTok | $5 / MTok | $8 / MTok | $0.20 / MTok<sup>2</sup> | $20 / MTok |
| Claude Opus 4.8 | $5 / MTok | $6.25 / MTok | $10 / MTok | $0.50 / MTok | $25 / MTok |
| Claude Opus 4.7 | $5 / MTok | $6.25 / MTok | $10 / MTok | $0.50 / MTok | $25 / MTok |
| Claude Opus 4.1 ([retired, except on Claude Models on Google Cloud (Google managed) and Bedrock](https://platform.claude.com/docs/en/about-claude/model-deprecations)) | $15 / MTok | $18.75 / MTok | $30 / MTok | $1.50 / MTok | $75 / MTok |
| Claude Sonnet 5.5 | $2 / MTok | $2.50 / MTok | $4 / MTok | $0.10 / MTok<sup>2</sup> | $10 / MTok |
| Claude Sonnet 5 | $2 / MTok<sup>3</sup> | $2.50 / MTok | $4 / MTok | $0.20 / MTok | $10 / MTok<sup>3</sup> |
| Claude Sonnet 4.6 | $3 / MTok | $3.75 / MTok | $6 / MTok | $0.30 / MTok | $15 / MTok |
| Claude Haiku 5.5 (for prompts up to 100,000 tokens) | $0.10 / MTok | $0.125 / MTok | $0.20 / MTok | $0.01 / MTok | $0.50 / MTok |
| Claude Haiku 5.5 (for prompts over 100,000 tokens) | $0.50 / MTok | $0.625 / MTok | $1 / MTok | $0.05 / MTok | $2.50 / MTok |
| Claude Haiku 4.5 | $1 / MTok | $1.25 / MTok | $2 / MTok | $0.10 / MTok | $5 / MTok |'
page() { printf '# Pricing\n\n%s\n%s\n\n* **MTok:** Million tokens.\n' "$HDR" "$1" > "$tmp/page.md"; }
# fresh: prices file = the real seed; page = fixture with optional sed edit of ROWS
fresh() { cp "$root/lib/prices.json" "$tmp/p.json"; page "$(printf '%s\n' "$ROWS" | sed "${1:-s/zzz/zzz/}")"; }
run() { PRICES_FILE="$tmp/p.json" PRICES_URL="file://$tmp/page.md" "$S" "$@" 2>"$tmp/err"; }

# real prices file shape
jq -e 'type == "array" and length > 0 and all(.[]; (keys | sort) == ["cache_read","cw1h","cw5m","input","model","output","since"]
  and all(.input,.cw5m,.cw1h,.cache_read,.output; type == "number" and . > 0))
  and (map([.model,.since]) | length) == (map([.model,.since]) | unique | length)' "$root/lib/prices.json" >/dev/null \
  && ok "real prices.json shape" || bad "real prices.json shape"
jq -e '[.[].model] | contains(["family:opus","family:sonnet","family:haiku","claude-opus-5-5"])' "$root/lib/prices.json" >/dev/null \
  && ok "family rows present" || bad "family rows present"

# default URL is the official one (never fetched here)
grep -q 'https://platform.claude.com/docs/en/about-claude/pricing.md' "$S" && ok "default url official" || bad "default url"

# trimmed real fixture matches the seed
fresh; out=$(run --check); eq "fixture matches seed: rc" 0 $?; eq "fixture matches seed: empty diff" "" "$out"
# absent models and family rows never count
fresh; page "$(printf '%s\n' "$ROWS" | grep -v 'Fable')"; out=$(run --check); eq "absent model -> 0" 0 $?
# changed price -> 10
fresh 's/| Claude Sonnet 4.6 | \$3 /| Claude Sonnet 4.6 | $4 /'; out=$(run --check); eq "changed price rc" 10 $?
case "$out" in *claude-sonnet-4-6*) ok "changed price diff names model" ;; *) bad "diff: $out" ;; esac
# new model -> 10
fresh; page "$ROWS
| Claude Zed 9 | \$1 / MTok | \$1 / MTok | \$1 / MTok | \$1 / MTok | \$1 / MTok |"; out=$(run --check); eq "new model rc" 10 $?
# names normalize: <sup> and (retired...) dropped
fresh; page "$ROWS
| Claude Zed 9<sup>1</sup> (retired, x) | \$1 / MTok | \$1 / MTok | \$1 / MTok | \$1 / MTok | \$1 / MTok |"; out=$(run --check)
case "$out" in *"+ claude-zed-9:"*) ok "name normalized" ;; *) bad "name: $out" ;; esac
# Haiku tier: first row kept (no change vs seed => 0 already shown); a changed 2nd tier is ignored
fresh 's/over 100,000 tokens) | \$0.50 /over 100,000 tokens) | $0.70 /'; run --check >/dev/null; eq "haiku 2nd tier ignored" 0 $?

# missing prices file
rm -f "$tmp/p.json"; run --check >/dev/null; eq "missing file rc" 1 $?
[ -e "$tmp/p.json" ] && bad "missing file created by --check" || ok "missing file still absent after --check"
run --apply --since 2030-01-01 >/dev/null; eq "missing file apply rc" 1 $?
[ -e "$tmp/p.json" ] && bad "missing file created by --apply" || ok "missing file still absent after --apply"

# AC5 failures: exit 1, file and pending price-diff.txt untouched
PD="$HOME/.claude/logs/price-diff.txt"
pdu() { eq "$1 price-diff.txt untouched" pending "$(cat "$PD")"; }
brk() { # name, rows-sed, [raw page]
  fresh "$2"; [ $# -ge 3 ] && printf '%s' "$3" > "$tmp/page.md"; local s; s=$(sha "$tmp/p.json"); echo pending > "$PD"
  run --apply --since 2030-01-01 >/dev/null; eq "$1 rc" 1 $?; eq "$1 file untouched" "$s" "$(sha "$tmp/p.json")"; pdu "$1"
}
brk "9 rows" '/Fable\|Mythos\|Opus 4\|Sonnet 4\|Haiku 4/d'
brk "missing current id" '/Opus 5.5/d'
brk "zero price" 's/| Claude Sonnet 4.6 | \$3 /| Claude Sonnet 4.6 | $0 /'
brk "thousands price" 's/| Claude Sonnet 4.6 | \$3 /| Claude Sonnet 4.6 | $1,000 /'
brk "missing column" 's/| Claude Sonnet 4.6 | \$3 \/ MTok |/| Claude Sonnet 4.6 |/'
brk "empty body" 's/a/a/' ""
brk "html body" 's/a/a/' '<!DOCTYPE html><html><body>nope</body></html>'
brk "no header" 's/a/a/' "$(printf '%s\n' "$ROWS")"
# fetch failure
fresh 's/| Claude Sonnet 4.6 | \$3 /| Claude Sonnet 4.6 | $4 /'; echo pending > "$PD"; rm -f "$tmp/page.md"
run --apply --since 2030-01-01 >/dev/null; eq "fetch failure rc" 1 $?; pdu "fetch failure"
# invalid prices file (validation failure)
fresh 's/| Claude Sonnet 4.6 | \$3 /| Claude Sonnet 4.6 | $4 /'; echo '[{"model":"x"}]' > "$tmp/p.json"; s=$(sha "$tmp/p.json"); echo pending > "$PD"
run --apply --since 2030-01-01 >/dev/null; eq "invalid file rc" 1 $?; eq "invalid file untouched" "$s" "$(sha "$tmp/p.json")"; pdu "invalid file"
# --since must be a real date
fresh 's/| Claude Sonnet 4.6 | \$3 /| Claude Sonnet 4.6 | $4 /'; s=$(sha "$tmp/p.json"); echo pending > "$PD"
run --apply --since 2026-13-45 >/dev/null; eq "since 2026-13-45 rejected" 1 $?; eq "bad date untouched" "$s" "$(sha "$tmp/p.json")"; pdu "bad date"

# apply
fresh 's/| Claude Sonnet 4.6 | \$3 /| Claude Sonnet 4.6 | $4 /'
echo stale > "$HOME/.claude/logs/price-diff.txt"
chmod 604 "$tmp/p.json"; old=$(jq -c '.[]' "$tmp/p.json")
run --apply --since 2030-01-01 >/dev/null; eq "apply rc" 0 $?
eq "apply keeps file mode" "-rw----r--" "$(ls -l "$tmp/p.json" | cut -c1-10)"
new=$(jq -c '.[]' "$tmp/p.json")
eq "apply old rows byte-equal" "$old" "$(printf '%s\n' "$new" | head -n "$(printf '%s\n' "$old" | wc -l)")"
eq "apply appended 1 row" 1 $(( $(printf '%s\n' "$new" | wc -l) - $(printf '%s\n' "$old" | wc -l) ))
jq -e 'last | .model == "claude-sonnet-4-6" and .since == "2030-01-01" and .input == 4' "$tmp/p.json" >/dev/null && ok "appended row" || bad "appended row"
eq "price-diff.txt emptied" 0 "$(wc -c < "$HOME/.claude/logs/price-diff.txt" | tr -d ' ')"
s=$(sha "$tmp/p.json"); run --apply --since 2030-02-01 >/dev/null; eq "second apply rc" 0 $?; eq "second apply appends nothing" "$s" "$(sha "$tmp/p.json")"
# since <= newest rejected
fresh 's/| Claude Sonnet 4.6 | \$3 /| Claude Sonnet 4.6 | $4 /'; s=$(sha "$tmp/p.json"); echo pending > "$PD"
run --apply --since 2026-11-03 >/dev/null; eq "since == newest rejected" 1 $?; eq "since rejected untouched" "$s" "$(sha "$tmp/p.json")"; pdu "since rejected"
run --apply --since 2020-01-01 >/dev/null; eq "since < newest rejected" 1 $?
# default since = today
run --apply >/dev/null; eq "default since rc" 0 $?
eq "default since = today" "$(date +%F)" "$(jq -r 'last.since' "$tmp/p.json")"

[ "$fail" = 0 ] && echo "all passed" || { echo "$fail failed"; exit 1; }
