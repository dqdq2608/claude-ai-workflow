#!/usr/bin/env bash
# Tests for hooks/resource-ledger.sh and bin/resource-cleanup.sh. No real Docker: a stub on PATH logs every call.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
hook="$root/hooks/resource-ledger.sh"; clean="$root/bin/resource-cleanup.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" DS="$tmp/ds" DLOG="$tmp/docker.log"
mkdir -p "$HOME/.claude/logs" "$tmp/bin" "$tmp/proj" "$tmp/other"
tsv="$HOME/.claude/logs/resources.tsv"
proj=$(cd "$tmp/proj" && pwd); other=$(cd "$tmp/other" && pwd)
cat >"$tmp/bin/docker" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$DLOG"
k() { echo "${1//[\/:=]/_}"; }
case $1 in
image) [ -e "$DS/img/$(k "${@: -1}")" ] && echo 1048576 || exit 1 ;;
volume) if [ "$2" = inspect ]; then [ -e "$DS/vol/$(k "$3")" ]; exit; fi ;;
ps) f=; p=; for a; do [ "$p" = --filter ] && f=$a; p=$a; done; [ -e "$DS/ps/$(k "$f")" ] && cat "$DS/ps/$(k "$f")" ;;
inspect) cat "$DS/wd/${@: -1}" 2>/dev/null ;;
esac
exit 0
EOF
chmod +x "$tmp/bin/docker"; export PATH="$tmp/bin:$PATH"
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
has() { case "$3" in *"$2"*) ok "$1" ;; *) bad "$1: wanted '$2' in: $3" ;; esac; }
lacks() { case "$3" in *"$2"*) bad "$1: unexpected '$2' in: $3" ;; *) ok "$1" ;; esac; }
reset() { rm -rf "$DS" "$tsv" "$DLOG"; mkdir -p "$DS"/{img,vol,ps,wd}; : >"$DLOG"; }
hook() { jq -nc --arg c "$1" --arg d "$proj" --argjson r "${2:-{\"stdout\":\"ok\"\}}" \
  '{tool_input:{command:$c},cwd:$d,tool_response:$r}' | "$hook"; echo $?; }
rows() { tail -n +2 "$tsv" 2>/dev/null | cut -f3,4,5; }
row() { printf 'T\t%s\t%s\t%s\t%s\t1\n' "$1" "$2" "$3" "${4:--}" >>"$tsv"; } # project kind ref [extra]
hdr() { printf 'time\tproject_path\tkind\tref\textra\tcreated\n' >"$tsv"; }
img() { touch "$DS/img/${1//[\/:=]/_}"; }

# --- ledger
reset
[ "$(hook 'docker build -t app:1 .')" = 0 ] && ok "exit 0"
has "header" "time	project_path	kind	ref	extra	created" "$(head -1 "$tsv")"
has "build" "build	app:1	-" "$(rows)"
has "project path" "$proj" "$(sed -n 2p "$tsv")"
reset; hook 'docker buildx build --tag=a:1 -t b:2 --tag c:3 .' >/dev/null
[ "$(rows | wc -l)" = 3 ] && ok "multiple tags" || bad "multiple tags: $(rows)"
reset; hook 'docker pull redis:7' >/dev/null; has pull "pulled	redis:7" "$(rows)"
reset; hook 'docker run --rm -v /a:/b -e X=1 -p 80:80 --name n --network h postgres:16 -c x' >/dev/null
[ "$(rows)" = "pulled	postgres:16	-" ] && ok "run image" || bad "run image: $(rows)"
mkdir -p "$proj/sub"; reset; hook 'docker compose -f sub/c.yml -p myp up -d' >/dev/null
has "compose -p" "compose	myp	$proj/sub" "$(rows)"
reset; mkdir -p "$proj/Sub"; hook 'cd x && docker compose up' >/dev/null
has "compose dir basename" "compose	proj	$proj" "$(rows)"
reset; hook 'docker volume create data' >/dev/null; has volume "volume	data" "$(rows)"
reset; hook 'lean-ctx -c docker build -t pre:1 .' >/dev/null; has "prefix tolerated" "build	pre:1" "$(rows)"
reset; hook 'docker build -t bad:1 .' '{"is_error":true}' >/dev/null
[ -e "$tsv" ] && bad "error skipped" || ok "error skipped"
reset; hook 'docker build -t bad:1 .' '{"exit_code":1}' >/dev/null
[ -e "$tsv" ] && bad "exit_code skipped" || ok "exit_code skipped"
reset; hook 'git commit -m "docker build -t x:1 ."' >/dev/null
[ -e "$tsv" ] && bad "commit msg ignored" || ok "commit msg ignored"
[ "$(echo 'not json' | "$hook"; echo $?)" = 0 ] && ok "bad stdin exit 0"

# --- cleanup
run() { "$clean" "$proj" "$@"; }
reset; hdr; row "$proj" build mine:1; img mine:1; row "$proj" volume vol1; touch "$DS/vol/vol1"
out=$(run); has "dry build" "build mine:1 1.0M present" "$out"; has "dry volume" "volume vol1 - present" "$out"
has "caches" "docker builder prune" "$out"; has "cache uv" "$HOME/.cache/uv" "$out"
lacks "dry-run no rmi" "rmi" "$(cat "$DLOG")"; lacks "dry-run no rm" "volume rm" "$(cat "$DLOG")"
reset; hdr; row "$proj" build gone:1; has "gone" "build gone:1 - gone" "$(run)"
reset; hdr; row "$proj" build mine:1; img mine:1; row "$proj" volume vol1; touch "$DS/vol/vol1"
row "$proj" compose cp "$proj"; echo c1 >"$DS/ps/label_com.docker.compose.project_cp"; echo "$proj" >"$DS/wd/c1"
row "$proj" pulled redis:7; img redis:7
out=$(run --apply)
has "apply build" "rmi mine:1" "$(cat "$DLOG")"; has "apply volume" "volume rm vol1" "$(cat "$DLOG")"
has "apply compose" "compose -p cp down -v --rmi local" "$(cat "$DLOG")"
lacks "pulled needs flag" "rmi redis:7" "$(cat "$DLOG")"
has "removed rows" "removed	mine:1	build" "$(rows)"
reset; hdr; row "$proj" pulled redis:7; img redis:7; run --apply --include-pulled >/dev/null
has "pulled with flag" "rmi redis:7" "$(cat "$DLOG")"
reset; hdr; row "$proj" build sh:1; row "$other" build sh:1; img sh:1; out=$(run --apply)
has "shared status" "build sh:1 1.0M shared" "$out"; lacks "shared kept" "rmi" "$(cat "$DLOG")"
reset; hdr; row "$other" build only:1; img only:1; run --apply >/dev/null
lacks "other project untouched" "rmi" "$(cat "$DLOG")"
reset; hdr; row "$proj" build used:1; img used:1; echo c9 >"$DS/ps/ancestor_used_1"; out=$(run --apply)
has "in-use status" "build used:1 1.0M in-use" "$out"; lacks "in-use kept" "rmi" "$(cat "$DLOG")"
reset; hdr; row "$proj" volume v2; touch "$DS/vol/v2"; echo c8 >"$DS/ps/volume_v2"; run --apply >/dev/null
lacks "volume in-use kept" "volume rm" "$(cat "$DLOG")"
reset; hdr; row "$proj" compose cp "$proj"; echo c1 >"$DS/ps/label_com.docker.compose.project_cp"; echo /elsewhere >"$DS/wd/c1"
out=$(run --apply); lacks "compose mismatch no down" "down" "$(cat "$DLOG")"; has "mismatch msg" "working_dir does not match" "$out"
[ $fail = 0 ] && echo "all passed"; exit $fail
