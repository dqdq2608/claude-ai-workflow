#!/usr/bin/env bash
# Link every skills/<name>/SKILL.md in this repo into ~/.claude/skills/<name>.
# Idempotent. Runs at SessionStart via hooks/active-plan.sh; safe to run by hand.
# Never replaces a real directory or a link to somewhere else: prints "skip: ..." instead.
# Removes links into this repo whose skill was deleted.
src="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)/skills"
dst="$HOME/.claude/skills"
mkdir -p "$dst"
for d in "$src"/*/; do
  d=${d%/}; n=${d##*/}; l="$dst/$n"
  [ -f "$d/SKILL.md" ] || continue
  if [ -L "$l" ]; then
    [ "$(readlink -f "$l")" = "$d" ] || echo "skip: $l links elsewhere ($(readlink "$l"))"
  elif [ -e "$l" ]; then
    echo "skip: $l exists and is not a link"
  else
    ln -s "$d" "$l" && echo "linked: $n"
  fi
done
for l in "$dst"/*; do
  [ -L "$l" ] && [ ! -e "$l" ] && [[ "$(readlink "$l")" == "$src"/* ]] && rm "$l" && echo "removed: ${l##*/}"
done
exit 0
