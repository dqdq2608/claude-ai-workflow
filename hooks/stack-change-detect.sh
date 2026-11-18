#!/usr/bin/env bash
# PreToolUse(Bash|Edit|Write|MultiEdit) hook: during an active plan, block stack changes (dependency manifests,
# package-add commands) that no in_progress task lists in its `files`. Exit 2 = block; stderr goes to the model.
# Exit 0 silently: no active plan, not a git repo, bad stdin, or a planned change.
# shortcut: Bash detection is regex on `;`/`&&`/`|`-split segments (command must start the segment), not a shell parse;
# upgrade to real parsing if compound commands slip through.
in=$(cat)
tool=$(jq -r '.tool_name // empty' <<<"$in" 2>/dev/null)
fp=$(jq -r '.tool_input.file_path // empty' <<<"$in" 2>/dev/null)
cmd=$(jq -r '.tool_input.command // empty' <<<"$in" 2>/dev/null)
cwd=$(jq -r '.cwd // empty' <<<"$in" 2>/dev/null)
cwd=${cwd:-.}

manifest() { # basename -> 0 if a stack manifest
  case "$1" in
    *.example|*.bak|*.md) return 1 ;;
    package.json|pyproject.toml|requirements*.txt|Dockerfile|Dockerfile.*|docker-compose*.y*ml|compose*.y*ml|go.mod|Cargo.toml|pom.xml|build.gradle*|composer.json|Gemfile) return 0 ;;
  esac
  return 1
}

# targets: manifest paths (abs) ; ecos: ecosystem regexes of basenames for package-add commands
targets=(); ecos=(); label=""
case "$tool" in
  Edit|Write|MultiEdit)
    [ -n "$fp" ] || exit 0
    manifest "$(basename "$fp")" || exit 0
    [[ "$fp" = /* ]] || fp="$cwd/$fp"
    targets+=("$fp"); label=$fp ;;
  Bash)
    [ -n "$cmd" ] || exit 0
    # Ignore data: heredoc bodies and -m/--message arguments (as in git-guard.sh).
    cmd=$(awk '
      t != "" { if ($0 == t) t = ""; next }
      { print }
      match($0, /<<-?[[:space:]]*["'"'"']?[A-Za-z_][A-Za-z0-9_]*/) {
        t = substr($0, RSTART, RLENGTH); sub(/^<<-?[[:space:]]*["'"'"']?/, "", t)
      }' <<<"$cmd" | sed -E "s/(-m|--message)(=|[[:space:]]+)(\"[^\"]*\"|'[^']*')/\1 MSG/g")
    pk='package\.json'; py='pyproject\.toml|requirements[^/]*\.txt'
    while IFS= read -r seg; do
      seg=${seg#"${seg%%[![:space:]({]*}"}
      # file edits: redirects, tee, sed -i
      rest=$seg
      while [[ "$rest" =~ \>\>?[[:space:]]*[\"\']?([^[:space:]\"\'\<\>]+) ]]; do
        manifest "$(basename "${BASH_REMATCH[1]}")" && { targets+=("${BASH_REMATCH[1]}"); label=$seg; }
        rest=${rest#*"${BASH_REMATCH[0]}"}
      done
      if [[ "$seg" =~ ^(sudo[[:space:]]+)?tee([[:space:]]|$) || "$seg" =~ (^|[[:space:]|])sed[[:space:]]+(-[a-zA-Z]*i|--in-place) ]]; then
        for w in $seg; do w=${w//[\"\']/}; manifest "$(basename "$w")" && { targets+=("$w"); label=$seg; }; done
      fi
      # package-add commands
      eco=""
      while read -r pat e; do
        [[ "$seg" =~ ^(sudo[[:space:]]+)?$pat([[:space:]]|$)(.*)$ ]] && { eco=$e; args=${BASH_REMATCH[$(( ${#BASH_REMATCH[@]} - 1 ))]}; break; }
      done <<EOF
npm[[:space:]]+(i|install|add) $pk
pnpm[[:space:]]+add $pk
yarn[[:space:]]+add $pk
uv[[:space:]]+add $py
poetry[[:space:]]+add $py
(pip3?|python3?[[:space:]]+-m[[:space:]]+pip)[[:space:]]+install $py
cargo[[:space:]]+add Cargo\.toml
go[[:space:]]+get go\.mod
composer[[:space:]]+require composer\.json
EOF
      [ -n "$eco" ] || continue
      # drop options that take a file/path value, then need a non-flag word (the package)
      args=$(sed -E 's/(^|[[:space:]])(-r|-e|-c|--requirement|--editable|--constraint)(=|[[:space:]]+)[^[:space:]]+//g' <<<"$args")
      [[ " $args " =~ [[:space:]](-g|--global)[[:space:]] ]] && continue
      for w in $args; do [[ "$w" != -* ]] && { ecos+=("$eco"); label=$seg; break; }; done
    done < <(sed -E 's/(&&|\|\||[;&|])/\n/g' <<<"$cmd")
    ;;
  *) exit 0 ;;
esac
[ ${#targets[@]} -gt 0 ] || [ ${#ecos[@]} -gt 0 ] || exit 0

# git root of cwd (or of the file's nearest existing dir)
dir=$cwd; [ "$tool" = Bash ] || { dir=$(dirname "$fp"); while [ ! -d "$dir" ] && [ "$dir" != / ]; do dir=$(dirname "$dir"); done; }
root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0
root=$(realpath -m "$root")

# in_progress tasks' files lines, from every active plan
planned=""
while IFS= read -r plan; do
  head -n 20 "$plan" | grep -qE 'Status:\**[[:space:]]*(Approved|In Progress)' || continue
  planned+=$'\n'$(awk '/^### T[0-9]+/ { st = 0 } /status:[[:space:]]*in_progress/ { st = 1 } st && /^-[[:space:]]+files:/ { print }' "$plan")
  active=1
done < <(find "$root/docs/plans" -name '*implementation-plan.md' 2>/dev/null)
[ -n "${active:-}" ] || exit 0
entries=$(sed -E 's/^-[[:space:]]+files:[[:space:]]*//; s/[][`]//g; s/,/\n/g' <<<"$planned" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//; s#^\./##')

for t in "${targets[@]}"; do
  [[ "$t" = /* ]] || t="$cwd/$t"
  rel=$(realpath -m "$t"); rel=${rel#"$root"/}
  grep -qxF -- "$rel" <<<"$entries" || { echo "Unplanned stack change ($label). Stop and report blocked. The Execute session fills a Change impact sheet (/cost-estimate) at Checkpoint C and asks the user to re-approve; only the plan writer adds the file to the task's files. If the plan is finished, mark it Done." >&2; exit 2; }
done
for e in "${ecos[@]}"; do
  while IFS= read -r f; do [[ "$(basename "${f:-/}")" =~ ^($e)$ ]] && continue 2; done <<<"$entries"
  echo "Unplanned stack change ($label). Stop and report blocked. The Execute session fills a Change impact sheet (/cost-estimate) at Checkpoint C and asks the user to re-approve; only the plan writer adds the file to the task's files. If the plan is finished, mark it Done." >&2; exit 2
done
exit 0
