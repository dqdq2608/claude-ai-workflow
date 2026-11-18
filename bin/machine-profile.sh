#!/usr/bin/env bash
# Machine profile as a markdown table. Usage: machine-profile.sh [--procs]
# --procs: processes in state D, and sleeping (>60s) descendants of `claude`.
# Always exits 0; docker calls are capped by `timeout 3`.
set -u

if [ "${1:-}" = "--procs" ]; then
  out=$(ps -eo pid=,ppid=,stat=,etimes=,comm=,wchan:24=,args= 2>/dev/null | awk '
    { pid=$1; par[pid]=$2; st[pid]=substr($3,1,1); el[pid]=$4; cm[pid]=$5; wc[pid]=$6
      a=""; for (i=7;i<=NF;i++) a=a (i>7?" ":"") $i; ar[pid]=a; ids[++n]=pid }
    END {
      for (k=1;k<=n;k++) { p=ids[k]; d=0; q=par[p]
        for (h=0; h<64 && q in par; h++) { if (cm[q]=="claude") { d=1; break } q=par[q] }
        if (st[p]=="D" || (d && st[p]=="S" && el[p]>60 && cm[p]!="claude"))
          printf "| %s | %s | %ss | %s |\n", st[p], wc[p], el[p], ar[p] }
    }')
  if [ -n "$out" ]; then
    printf '| state | wchan | elapsed | command |\n|---|---|---|---|\n%s\n' "$out"
  else
    echo "none waiting"
  fi
  exit 0
fi

gib() { awk -v k="$1" 'BEGIN { printf "%.1f GiB", k/1048576 }'; }
disk() { # path -> "size / used / free"
  local s u f
  read -r s u f < <(df -Pk "$1" 2>/dev/null | awk 'NR==2 { print $2, $3, $4 }')
  if [ -n "${s:-}" ]; then echo "$(gib "$s") / $(gib "$u") / $(gib "$f")"; else echo unavailable; fi
}

droot=""; dsum="docker: unavailable"
if command -v docker >/dev/null 2>&1; then
  droot=$(timeout 3 docker info --format '{{.DockerRootDir}}' 2>/dev/null </dev/null) || droot=""
  if [ -n "$droot" ]; then
    dsum=$(timeout 3 docker system df 2>/dev/null </dev/null | awk 'NR>1 { printf "%s%s %s (reclaimable %s)", sep, $1, $(NF-1), $NF; sep="; " }')
    [ -n "$dsum" ] || dsum="docker: unavailable"
  fi
fi
if [ -z "$droot" ]; then
  if [ -d /var/lib/docker ]; then droot=/var/lib/docker; else droot=$PWD; fi
fi

mt=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null)
ma=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo 2>/dev/null)
ram=unavailable; [ -n "$mt" ] && ram="$(gib "$mt") total / $(gib "${ma:-0}") free"

gpu=none
if command -v nvidia-smi >/dev/null 2>&1; then
  g=$(timeout 3 nvidia-smi --query-gpu=name,memory.total,memory.used --format=csv,noheader,nounits 2>/dev/null </dev/null | head -1)
  [ -n "$g" ] && gpu=$(echo "$g" | awk -F', *' '{ printf "%s, %s MiB total / %s MiB used", $1, $2, $3 }')
fi

echo "| resource | value |"
echo "|---|---|"
echo "| disk / (size / used / free) | $(disk /) |"
echo "| docker root $droot (size / used / free) | $(disk "$droot") |"
echo "| RAM | $ram |"
echo "| nproc | $(nproc 2>/dev/null || echo unavailable) |"
echo "| GPU | $gpu |"
echo "| docker system df | $dsum |"
exit 0
