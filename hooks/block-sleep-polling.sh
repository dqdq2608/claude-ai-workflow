#!/usr/bin/env bash
# PreToolUse(Bash) hook: block bare long sleeps used as polling (e.g. `sleep 540; echo tick`).
# Allows short sleeps and sleeps inside real commands (`sleep 2 && curl ...`, `until ...; do sleep 2; done`).
# Exit 2 = block the tool call; stderr is shown to the model.
cmd=$(jq -r '.tool_input.command // empty' 2>/dev/null)
# Bare sleep, optionally followed only by an echo: `sleep N`, `sleep N; echo x`, `sleep N && echo x`
re='^[[:space:]]*sleep[[:space:]]+([0-9]+)([smh]?)[[:space:]]*((;|&&)[[:space:]]*echo[^;&|]*)?[[:space:]]*$'
if [[ "$cmd" =~ $re ]]; then
  n=${BASH_REMATCH[1]}; case ${BASH_REMATCH[2]} in m) n=$((n*60));; h) n=$((n*3600));; esac
fi
if [ "${n:-0}" -gt 30 ]; then
  echo "Blocked: bare 'sleep' polling. Background agents and commands notify you automatically when done — end your turn instead. For an external wait (server, CI) use one command with a stop condition and timeout: timeout 120 bash -c 'until <check>; do sleep 2; done'." >&2
  exit 2
fi
exit 0
