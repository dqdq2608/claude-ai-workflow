#!/usr/bin/env bash
# run by the user only
# Usage: resource-cleanup.sh [project_dir] [--apply] [--include-pulled]
# Reads ~/.claude/logs/resources.tsv (written by hooks/resource-ledger.sh) and lists this project's Docker
# resources as `kind ref size status` (present|gone|in-use|shared), plus shared caches with the manual command to clear them.
# Dry-run by default. --apply removes only this project's PRESENT rows: build -> docker rmi; compose -> down -v --rmi local
# (only when a container of the project is labelled with working_dir == the ledger path); volume -> docker volume rm;
# pulled -> only with --include-pulled. Never removes refs shared with another project's rows, images used by a
# container, or caches. Appends `removed` rows to the ledger.
set -u
apply=0 pulled=0 d=
for a in "$@"; do
  case $a in --apply) apply=1 ;; --include-pulled) pulled=1 ;; *) d=$a ;; esac
done
d=$(cd "${d:-.}" && pwd) || exit 1
root=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || root=$d
log=$HOME/.claude/logs/resources.tsv
tab=$'\t'

hr() { numfmt --to=iec "$1" 2>/dev/null || echo "$1"; }
shared() { # ref: also in another project's rows?
  awk -F'\t' -v p="$root" -v r="$1" '$3!="removed" && $3!="kind" && $2!=p && $4==r {f=1} END {exit !f}' "$log"
}
inuse() { [ -n "$(docker ps -a -q --filter "$1" 2>/dev/null)" ]; }
status() { # kind ref -> "size status"
  local sz=- st=present
  case $1 in
  build | pulled)
    sz=$(docker image inspect -f '{{.Size}}' "$2" 2>/dev/null) || { echo "- gone"; return; }
    sz=$(hr "$sz")
    if shared "$2"; then st=shared; elif inuse "ancestor=$2"; then st=in-use; fi ;;
  volume)
    docker volume inspect "$2" >/dev/null 2>&1 || { echo "- gone"; return; }
    if shared "$2"; then st=shared; elif inuse "volume=$2"; then st=in-use; fi ;;
  compose)
    inuse "label=com.docker.compose.project=$2" || { echo "- gone"; return; }
    if shared "$2"; then st=shared; fi ;;
  esac
  echo "$sz $st"
}
removed() { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$root" removed "$2" "$1" "$(date +%s)" >>"$log"; } # kind ref
compose_ok() { # name wd: every container of the project must carry working_dir == wd
  local ids id n=0
  ids=$(docker ps -a -q --filter "label=com.docker.compose.project=$1" 2>/dev/null)
  for id in $ids; do
    n=1; [ "$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$id" 2>/dev/null)" = "$2" ] || return 1
  done
  [ $n = 1 ]
}

echo "project: $root$([ $apply = 1 ] && echo ' (apply)' || echo ' (dry-run)')"
if [ -f "$log" ]; then
  while IFS="$tab" read -r kind ref extra; do
    read -r sz st <<<"$(status "$kind" "$ref")"
    echo "$kind $ref $sz $st"
    [ $apply = 1 ] && [ "$st" = present ] || continue
    case $kind in
    build) docker rmi "$ref" >/dev/null 2>&1 && removed build "$ref" ;;
    pulled) [ $pulled = 1 ] && docker rmi "$ref" >/dev/null 2>&1 && removed pulled "$ref" ;;
    volume) docker volume rm "$ref" >/dev/null 2>&1 && removed volume "$ref" ;;
    compose)
      if compose_ok "$ref" "$extra"; then
        docker compose -p "$ref" down -v --rmi local >/dev/null 2>&1 && removed compose "$ref"
      else
        echo "  skip compose $ref: working_dir does not match $extra"
      fi ;;
    esac
  done < <(awk -F'\t' -v p="$root" '$2==p && $3!="removed" && $3!="kind" && !seen[$3 FS $4]++ {print $3 "\t" $4 "\t" $5}' "$log")
else
  echo "no ledger at $log"
fi

echo "shared caches (never removed here; clear manually):"
for c in uv pip huggingface; do
  p=$HOME/.cache/$c
  [ -e "$p" ] && echo "  $p $(du -sh "$p" 2>/dev/null | cut -f1)  rm -rf $p" || echo "  $p absent"
done
bc=$(docker system df --format '{{.Type}}\t{{.Size}}' 2>/dev/null | awk -F'\t' '/Build Cache/ {print $2}')
echo "  docker builder cache ${bc:-?}  docker builder prune"
exit 0
