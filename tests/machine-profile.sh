#!/usr/bin/env bash
# Tests for bin/machine-profile.sh. Self-contained: temp HOME, stubbed df/docker/nvidia-smi/ps.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
mp="$root/bin/machine-profile.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"; mkdir -p "$HOME" "$tmp/bin"
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
expect() { case "$3" in *"$2"*) ok "$1" ;; *) bad "$1: wanted '$2' in: $3" ;; esac; }
stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
run() { PATH="$tmp/bin:$PATH" "$mp" "$@" 2>&1; }

stub df 'echo "Filesystem 1K-blocks Used Available Use% Mounted on"; echo "/dev/x 104857600 52428800 52428800 50% /"'
stub docker 'case "$1" in info) echo /data/docker ;; system) printf "TYPE TOTAL ACTIVE SIZE RECLAIMABLE\nImages 3 1 2GB 1GB\n" ;; esac'
stub nvidia-smi 'echo "Tesla T4, 15360, 1024"'
stub ps 'echo "1 0 S 100 init - /sbin/init"'

out=$(run); rc=$?
expect "disk" "| disk / (size / used / free) | 100.0 GiB / 50.0 GiB / 50.0 GiB |" "$out"
expect "docker root" "docker root /data/docker" "$out"
expect "ram" "GiB total" "$out"
expect "nproc" "| nproc | $(nproc) |" "$out"
expect "gpu" "Tesla T4, 15360 MiB total / 1024 MiB used" "$out"
expect "docker df" "Images 2GB (reclaimable 1GB)" "$out"
[ $rc = 0 ] && ok "exit 0" || bad "exit $rc"

# no docker / no nvidia-smi: PATH holds only essentials
mkdir "$tmp/min"
for c in df awk nproc timeout head cat sleep env bash; do ln -s "$(command -v $c)" "$tmp/min/$c"; done
out=$(PATH="$tmp/min" "$mp" 2>&1); rc=$?
expect "no docker" "docker: unavailable" "$out"
expect "no gpu" "| GPU | none |" "$out"
[ $rc = 0 ] && ok "no tools exit 0" || bad "no tools exit $rc"

# hanging docker
stub docker 'exec sleep 30'
s=$SECONDS; out=$(run); rc=$?; el=$((SECONDS - s))
[ $el -lt 6 ] && ok "hang < 6s (${el}s)" || bad "hang took ${el}s"
expect "hang unavailable" "docker: unavailable" "$out"
[ $rc = 0 ] && ok "hang exit 0" || bad "hang exit $rc"

# docker info failing -> fallback root
stub docker 'exit 1'
out=$(run)
want=$PWD; [ -d /var/lib/docker ] && want=/var/lib/docker
expect "fallback root" "docker root $want " "$out"

# --procs, nothing waiting
out=$(run --procs)
[ "$out" = "none waiting" ] && ok "procs none" || bad "procs: $out"

[ $fail = 0 ] && echo "all passed"; exit $fail
