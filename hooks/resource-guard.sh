#!/usr/bin/env bash
# PreToolUse(Bash) hook: block disk-heavy commands when free disk is low. Exit 2 = block; stderr goes to the model.
# Build-class (image build/pull, big ML pip installs, HF/LFS downloads): blocked when free GB < RG_WARN_GB (default 30).
# Run-class (docker run, compose up): blocked when free GB < RG_RESERVE_GB (default max(10% of disk, 10)).
# Thresholds come only from the hook's own environment. Any doubt (bad stdin, df failure) allows.
# shortcut: regex on the command string with quoted text removed; `bash -c "docker build"` and `docker image build`
# are not seen; upgrade to real shell parsing if heavy commands slip through.
in=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$in" 2>/dev/null)
[ -n "$cmd" ] || exit 0
# Drop data, not commands: heredoc bodies, quoted strings (covers -m messages and echo/grep args); then split into subcommands.
# Exception: a quoted single token starting with torch/tensorflow/jax keeps its content so `pip install "torch>=2"` is
# seen; only the pip package check reads bare package names, so an echo/commit-message mention still cannot block.
cmd=$(awk '
  t != "" { if ($0 == t) t = ""; next }
  { print }
  match($0, /<<-?[[:space:]]*["'"'"']?[A-Za-z_][A-Za-z0-9_]*/) {
    t = substr($0, RSTART, RLENGTH); sub(/^<<-?[[:space:]]*["'"'"']?/, "", t)
  }' <<<"$cmd" | sed -zE "s/\\\\\n/ /g; s/\"((torch|tensorflow|jax)[^\"[:space:];&|()]*)\"/\\1/g; s/'((torch|tensorflow|jax)[^'[:space:];&|()]*)'/\\1/g; s/\"[^\"]*\"/Q/g; s/'[^']*'/Q/g" | tr ';&|()\n' '\n\n\n\n\n\n')

w='[[:space:]]'
KB=1048576
num() { [[ "$1" =~ ^[0-9]+$ ]] && echo "$1" || echo "$2"; }

# check <build|run> <docker|home>
check() {
  local class=$1 kind=$2 path root df_line size avail thr_kb
  if [ "$kind" = docker ]; then
    root=$(timeout 3 docker info --format '{{.DockerRootDir}}' 2>/dev/null)
    if [ -n "$root" ]; then path=$root; elif [ -d /var/lib/docker ]; then path=/var/lib/docker; else path=.; fi
  else path=$HOME; fi
  df_line=$(df -Pk "$path" 2>/dev/null | awk 'NR==2 {print $2, $4}')
  read -r size avail <<<"$df_line"
  [[ "$size" =~ ^[0-9]+$ && "$avail" =~ ^[0-9]+$ ]] || return 0
  if [ "$class" = build ]; then
    thr_kb=$(( $(num "${RG_WARN_GB:-}" 30) * KB ))
  elif [ -n "${RG_RESERVE_GB:-}" ] && [[ "$RG_RESERVE_GB" =~ ^[0-9]+$ ]]; then
    thr_kb=$(( RG_RESERVE_GB * KB ))
  else
    thr_kb=$(( size / 10 )); [ $thr_kb -ge $(( 10 * KB )) ] || thr_kb=$(( 10 * KB ))
  fi
  [ "$avail" -lt "$thr_kb" ] || return 0
  {
    echo "Blocked: $class-class command with low disk. Free $(awk -v a="$avail" 'BEGIN{printf "%.1f", a/1048576}') GB < threshold $(awk -v a="$thr_kb" 'BEGIN{printf "%.1f", a/1048576}') GB ($path)."
    df -h "$path" 2>/dev/null | tail -1
    timeout 3 docker system df 2>/dev/null
    echo "Stop and report blocked; the Execute session checks the Resource budget (/cost-estimate) and asks the user (Checkpoint C). Do not retry or work around."
  } >&2
  exit 2
}

while IFS= read -r s; do
  # strip allowed prefixes: sudo, time, VAR=x
  while [[ "$s" =~ ^${w}*((sudo|time)${w}+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*${w}+)(.*)$ ]]; do s=${BASH_REMATCH[3]}; done
  s=${s#"${s%%[![:space:]]*}"}
  [[ "$s" =~ (^|${w})--help(${w}|$) ]] && continue
  if [[ "$s" =~ ^(docker${w}+compose|docker-compose)(${w}|$)(.*)$ ]]; then
    rest=" ${BASH_REMATCH[3]} "
    # compose subcommand = first non-option word, skipping values of options that take one
    read -ra a <<<"${BASH_REMATCH[3]}"; sub=; i=0
    while [ $i -lt ${#a[@]} ]; do
      case ${a[i]} in
        -f|--file|-p|--project-name|--profile|--project-directory|--env-file|--ansi|--progress|--parallel) i=$((i+2)) ;;
        -*) i=$((i+1)) ;;
        *) sub=${a[i]}; break ;;
      esac
    done
    if [ "$sub" = up ]; then
      if [[ "$rest" =~ ${w}--build${w} ]]; then check build docker; else check run docker; fi
    elif [ "$sub" = build ]; then check build docker; fi
  elif [[ "$s" =~ ^docker${w}+((buildx${w}+)?build|pull)(${w}|$) ]]; then check build docker
  elif [[ "$s" =~ ^docker${w}+run(${w}|$) ]]; then check run docker
  elif [[ "$s" =~ ^(huggingface-cli|hf)${w}+download(${w}|$) || "$s" =~ ^git${w}+lfs${w}+pull(${w}|$) ]]; then check build home
  elif [[ "$s" =~ ^(pip3?|python3?${w}+-m${w}+pip|uv${w}+pip)${w}+install(${w}|$) ]] \
    && [[ "$s" =~ ${w}(torch|tensorflow|jax)([[:space:]=\<\>~!,\[]|$) ]]; then check build home
  fi
done <<<"$cmd"
exit 0
