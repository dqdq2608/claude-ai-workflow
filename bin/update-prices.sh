#!/usr/bin/env bash
# Sync lib/prices.json with the official Anthropic pricing page.
# Usage: update-prices.sh [--check] | --apply [--since YYYY-MM-DD]   [--url URL]
# Env: PRICES_URL, PRICES_FILE. Exit: 0 no change, 10 changes (--check), 1 failure.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
url=${PRICES_URL:-https://platform.claude.com/docs/en/about-claude/pricing.md}
file=${PRICES_FILE:-$here/../lib/prices.json}
mode=check; since=$(date +%F)
die() { echo "update-prices: $*" >&2; exit 1; }
while [ $# -gt 0 ]; do
  case "$1" in
    --check) mode=check ;; --apply) mode=apply ;;
    --since) since=${2:-}; shift ;; --url) url=${2:-}; shift ;;
    *) die "unknown arg: $1" ;;
  esac; shift
done
case "$since" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) die "bad --since: $since" ;; esac
# real calendar date: GNU date -d, else BSD date -j -f (which normalizes 2026-13-45, so the compare catches it)
[ "$(date -d "$since" +%F 2>/dev/null || date -j -f %F "$since" +%F 2>/dev/null)" = "$since" ] || die "bad --since: $since"
[ -f "$file" ] || die "missing prices file: $file"

# AC1 shape: array of {model,since,input,cw5m,cw1h,cache_read,output}, prices > 0, unique (model,since).
shape='type == "array" and all(.[]; (keys_unsorted | sort) == (["cache_read","cw1h","cw5m","input","model","output","since"])
  and (.model|type) == "string" and (.since|type) == "string"
  and all(.input,.cw5m,.cw1h,.cache_read,.output; type == "number" and . > 0))
  and (map([.model,.since]) | length) == (map([.model,.since]) | unique | length)'
jq -e "$shape" "$file" >/dev/null 2>&1 || die "invalid prices file: $file"

body=$(curl -fsS -m 30 "$url") || die "fetch failed: $url"
rows=$(printf '%s\n' "$body" | awk -F'|' '
  function price(s) {
    gsub(/<sup>[^<]*<\/sup>/, "", s)
    if (s !~ /^ *\$/) return ""
    sub(/^ *\$/, "", s); sub(/ .*$/, "", s)
    if (s !~ /^[0-9.]+$/ || s + 0 <= 0) return ""
    return s
  }
  !hdr && /^\|/ && /5m cache writes/ { hdr = 1; next }
  hdr && !/^\|/ { done = 1 }
  hdr && !done && /^\| Claude / {
    if (NF < 8) { print "row with missing column: " $2 > "/dev/stderr"; bad = 1; next }
    n = $2; gsub(/<sup>.*<\/sup>/, "", n); sub(/^ +/, "", n); sub(/ *\(.*$/, "", n); sub(/ +$/, "", n)
    n = tolower(n); gsub(/[ .]/, "-", n)
    line = n
    for (i = 3; i <= 7; i++) {
      p = price($i)
      if (p == "") { print "bad price in " n ": " $i > "/dev/stderr"; bad = 1; next }
      line = line "\t" p
    }
    if (!(n in seen)) { seen[n] = 1; print line }
  }
  END { if (!hdr) { print "no table with \"5m cache writes\" header" > "/dev/stderr"; exit 1 } exit bad }') || die "parse failed"
[ "$(printf '%s\n' "$rows" | grep -c .)" -ge 10 ] || die "parse failed: fewer than 10 rows"
parsed=$(printf '%s\n' "$rows" | jq -Rn '[inputs | split("\t") | {model: .[0], input: (.[1]|tonumber), cw5m: (.[2]|tonumber), cw1h: (.[3]|tonumber), cache_read: (.[4]|tonumber), output: (.[5]|tonumber)}]') || die "parse failed"
echo "$parsed" | jq -e '(map(.model)) as $m | all(["claude-opus-5-5","claude-sonnet-5-5","claude-haiku-5-5"][]; . as $x | $m | index($x))' >/dev/null \
  || die "parse failed: missing current claude-opus-5-5/sonnet-5-5/haiku-5-5"

# Changed/new exact-ID rows vs the newest row per model ("old" = that row or null).
changed=$(jq -n --slurpfile cur "$file" --argjson p "$parsed" '$p | map(. as $r
  | ($cur[0] | map(select(.model == $r.model)) | sort_by(.since) | last) as $o
  | select($o == null or ($o | del(.since)) != $r) | $r + {old: $o})')
diff=$(echo "$changed" | jq -r '.[] | (.old) as $o | del(.old) as $n
  | if $o then "~ \($n.model): \($o | del(.since,.model) | tojson) -> \($n | del(.model) | tojson)" else "+ \($n.model): \($n | del(.model) | tojson)" end')

if [ "$mode" = check ]; then
  [ -z "$diff" ] && exit 0
  echo "$diff"; exit 10
fi

# Side effects (prices file, price-diff.txt) only after every check passed.
clear_pending() { mkdir -p "$HOME/.claude/logs" && : > "$HOME/.claude/logs/price-diff.txt"; }
[ -z "$diff" ] && { clear_pending; exit 0; }
echo "$changed" | jq -e --arg s "$since" 'all(.[]; .old == null or .old.since < $s)' >/dev/null \
  || die "--since $since is not after the newest existing row of a changed model"
tmp=$(mktemp "$file.XXXXXX") || die "cannot create temp file"
trap 'rm -f "$tmp"' EXIT
cp -p "$file" "$tmp" || die "cannot create temp file" # keep prices.json's mode (mktemp is 0600); `>` below keeps it
jq --argjson c "$changed" --arg s "$since" '. + ($c | map({model, since: $s, input, cw5m, cw1h, cache_read, output}))' "$file" \
  | jq -r 'map(tojson) | "[\n" + join(",\n") + "\n]"' > "$tmp" || die "write failed"
jq -e "$shape" "$tmp" >/dev/null 2>&1 || die "result failed validation; file untouched"
mv "$tmp" "$file" || die "mv failed"
clear_pending
echo "$diff"
