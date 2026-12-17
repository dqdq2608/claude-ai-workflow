#!/usr/bin/env bash
# Structural proxy: is the plan Done, the code map in sync with the branch, the roadmap ticked?
# Usage: docs-check.sh <implementation-plan.md> [--base <ref>]   (run from the repo root)
# Exit 0 = ok, 1 = problems (one `docs-check: <problem>` line each), 2 = usage.
usage() { echo "usage: docs-check.sh <implementation-plan.md> [--base <ref>]" >&2; exit 2; }
[ $# -ge 1 ] && [ -r "$1" ] || usage
plan=$1; shift; base=
while [ $# -gt 0 ]; do
  case $1 in --base) [ $# -ge 2 ] || usage; base=$2; shift 2 ;; *) usage ;; esac
done
root=$(git rev-parse --show-toplevel 2>/dev/null) || root=$PWD
cd "$root" || exit 2
if [ -n "$base" ] && ! git rev-parse -q --verify "$base^{commit}" >/dev/null; then
  echo "docs-check: --base '$base' is not a commit" >&2; exit 2
fi
probs=()
bad() { probs+=("docs-check: $*"); }

# (a) status
status=$(sed -n '2s/.*Status: *\([^ ·]*\).*/\1/p' "$plan")
[ "$status" = Done ] || bad "plan Status is '${status:-missing}', not Done"

# (e) milestone plans must declare Steps
steps=$(sed -n '1,10s/^Steps: *//p' "$plan" | head -1 | tr ',' ' ')
case $(basename "$plan") in milestone-*) [ -n "$steps" ] || bad "milestone plan has no Steps: header" ;; esac
read -ra stepv <<<"$steps"   # array split: tokens like `*` are never globbed

# (d) roadmap
road=$(awk '/^## /{s=($0 ~ /^## Build Steps/)} s' plan.md 2>/dev/null)
ticked=()
for n in "${stepv[@]}"; do
  [[ $n =~ ^[0-9]+$ ]] || { bad "invalid step token in Steps: header: '$n'"; continue; }
  if grep -qF "[x] Step $n " <<<"$road"; then ticked+=("Step $n"); else bad "Step $n not ticked in plan.md roadmap"; fi
done
next=$(grep -o '\[ \] Step [0-9]* ' <<<"$road" | grep -o '[0-9]*' | sort -n | head -1)
if [ -n "$next" ]; then next="Step $next"; elif [ -n "$road" ]; then next="roadmap complete"; else next="no roadmap"; fi

# (f) full-suite header, and suite evidence on every verified task
suite=$(sed -n '1,10s/^Suite://p' "$plan" | head -1)
read -r suite <<<"$suite"   # trim
case $suite in
  legacy) ;;
  *)
    case $suite in ''|n/a) bad "plan has no usable Suite: header" ;; esac
    while IFS= read -r id; do bad "$id verified without suite evidence"; done < <(awk '
      function end() { if (id && st && !ev) print id; id=""; st=ev=0 }
      /^###? / { end(); if ($1 == "###" && $2 ~ /^T[0-9]+$/) id=$2; next }
      /^- owner:.* status: *verified/ { st=1 }
      /^- evidence:.*suite:/ { ev=1 }
      END { end() }' "$plan") ;;
esac

# code map: first Path(s) table in docs/architecture.md, else plan.md
mapf=; for f in docs/architecture.md plan.md; do grep -qs '^|.*Path(s)' "$f" && { mapf=$f; break; }; done
if [ -z "$mapf" ]; then
  echo "docs-check: note: no code map (Path(s) table), map rules skipped"
else
  mapp=()
  while IFS= read -r p; do mapp+=("$p"); done < <(awk -F'|' '
    /^\|/ { if (!col) { for (i=2;i<NF;i++) { c=$i; gsub(/^ +| +$/,"",c); if (c=="Path(s)") col=i } ; next }
            if ($0 ~ /^\|[ :|-]+$/) next
            c=$col; while (match(c, /`[^`]+`/)) { t=substr(c,RSTART+1,RLENGTH-2); c=substr(c,RSTART+RLENGTH)
              if (t ~ /[\/.]/) { sub(/:[0-9]+$/,"",t); sub(/\/$/,"",t); print t } } next }
    col { exit }' "$mapf")
  # (b) every map path exists
  for p in "${mapp[@]}"; do
    if [[ $p == *[*?[]* ]]; then compgen -G "$p" >/dev/null || bad "code-map path matches nothing: $p"
    else [ -e "$p" ] || bad "code-map path does not exist: $p"; fi
  done
  # (c) added files covered by the map
  if [ -z "$base" ]; then
    for b in origin/HEAD main master; do git rev-parse -q --verify "$b^{commit}" >/dev/null && { base=$b; break; }; done
  fi
  if [ -z "$base" ]; then echo "docs-check: note: no base ref found, added-files rule skipped"
  elif ! added=$(git diff --no-renames --diff-filter=A --name-only "$base"...HEAD 2>&1); then
    bad "cannot diff against base $base: ${added%%$'\n'*}"
  else
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      # shortcut: exempt set is hardcoded (docs, tests, *.md, root files, dotfiles); upgrade when a repo needs a different exempt list
      case $f in docs/*|tests/*|*.md|.*|*/.*) continue ;; */*) ;; *) continue ;; esac
      # shortcut: `*` in a map glob also matches `/` here (looser than compgen -G in rule b); upgrade if a map needs single-segment globs
      cov=0; for p in "${mapp[@]}"; do [[ $f == $p || $f == $p/* ]] && { cov=1; break; }; done
      [ $cov = 1 ] || bad "added file not covered by code map: $f"
    done <<<"$added"
  fi
fi

if [ ${#probs[@]} -gt 0 ]; then printf '%s\n' "${probs[@]}"; exit 1; fi
list=$(IFS=,; echo "${ticked[*]}" | sed 's/,/, /g'); [ -n "$list" ] || list=none
echo "docs-check: ok (steps ticked: $list; next: $next)"
