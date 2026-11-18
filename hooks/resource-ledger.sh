#!/usr/bin/env bash
# PostToolUse(Bash) hook: record Docker resources a command created or pulled, so bin/resource-cleanup.sh
# can later remove only what this project made. Appends TSV rows
# `time project_path kind ref extra created` to ~/.claude/logs/resources.tsv. ALWAYS exits 0.
# Kinds: build (docker build -t X), pulled (docker pull X / image of docker run X), compose (up), volume (create).
# shortcut: regex/tokenizer on the command string (quotes dropped, no variable or $(...) expansion);
# upgrade to real shell parsing if commands slip through.
in=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$in" 2>/dev/null)
cwd=$(jq -r '.cwd // empty' <<<"$in" 2>/dev/null)
[ -n "$cmd" ] || exit 0
# Skip when the response clearly reports an error.
jq -e '(.tool_response|type)=="object" and (.tool_response.is_error==true or ((.tool_response.exit_code // .tool_response.exitCode // 0)!=0))
  or ((.tool_response|type)=="string" and (.tool_response|test("^Error")))' <<<"$in" >/dev/null 2>&1 && exit 0
# Ignore heredoc bodies and -m/--message arguments (data, not commands).
cmd=$(awk '
  t != "" { if ($0 == t) t = ""; next }
  { print }
  match($0, /<<-?[[:space:]]*["'"'"']?[A-Za-z_][A-Za-z0-9_]*/) {
    t = substr($0, RSTART, RLENGTH); sub(/^<<-?[[:space:]]*["'"'"']?/, "", t)
  }' <<<"$cmd" | sed -E "s/(-m|--message)(=|[[:space:]]+)(\"[^\"]*\"|'[^']*')/\1 MSG/g")

dir=${cwd:-$PWD}
root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || root=$dir
log=$HOME/.claude/logs/resources.tsv
add() { # kind ref extra
  [ -n "$2" ] || return 0
  mkdir -p "${log%/*}" 2>/dev/null
  [ -s "$log" ] || printf 'time\tproject_path\tkind\tref\textra\tcreated\n' >"$log" 2>/dev/null
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$root" "$1" "$2" "${3:--}" "$(date +%s)" >>"$log" 2>/dev/null
}

while IFS= read -r seg; do
  [[ "$seg" =~ (^|[[:space:]])docker[[:space:]]+(.*)$ ]] || continue
  read -ra t <<<"${BASH_REMATCH[2]//[\"\']/}"
  sub=${t[0]:-}
  if [ "$sub" = buildx ]; then t=("${t[@]:1}"); sub=${t[0]:-}; fi
  case $sub in
  build)
    for ((i = 1; i < ${#t[@]}; i++)); do
      case ${t[i]} in
      -t | --tag) add build "${t[i + 1]:-}"; i=$((i + 1)) ;;
      -t=* | --tag=*) add build "${t[i]#*=}" ;;
      esac
    done ;;
  pull)
    for x in "${t[@]:1}"; do [[ $x == -* ]] || { add pulled "$x"; break; }; done ;;
  run)
    skip=0
    for x in "${t[@]:1}"; do
      if ((skip)); then skip=0; continue; fi
      case $x in
      -v | -e | -p | --name | --network | -w | -u | --env-file | --mount | --entrypoint) skip=1 ;;
      -*) ;;
      *) add pulled "$x"; break ;;
      esac
    done ;;
  compose)
    f=; p=; up=0
    for ((i = 1; i < ${#t[@]}; i++)); do
      case ${t[i]} in
      -f | --file) f=${t[i + 1]:-}; i=$((i + 1)) ;;
      -p | --project-name) p=${t[i + 1]:-}; i=$((i + 1)) ;;
      up) up=1; break ;;
      esac
    done
    if ((up)); then
      cdir=$dir
      if [ -n "$f" ]; then
        [[ $f == /* ]] && fd=$f || fd=$dir/$f
        cdir=$(cd "$(dirname "$fd")" 2>/dev/null && pwd) || cdir=$dir
      fi
      add compose "${p:-$(basename "$cdir" | tr '[:upper:]' '[:lower:]')}" "$cdir"
    fi ;;
  volume)
    if [ "${t[1]:-}" = create ]; then
      for x in "${t[@]:2}"; do [[ $x == -* ]] || { add volume "$x"; break; }; done
    fi ;;
  esac
done < <(tr ';&|' '\n\n\n' <<<"$cmd")
exit 0
