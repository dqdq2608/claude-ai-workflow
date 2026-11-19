#!/usr/bin/env bash
# PreToolUse(Bash) hook for git safety.
# 1. Before creating a branch (`git checkout -b|-B`, `git switch -c|-C|--create`): `git fetch` and
#    `git rebase --autostash` the current branch onto its upstream, so the new branch starts from the latest code.
#    If the rebase fails, abort it and block the command.
# 2. Never merge into main/master directly: block `git merge` while on main/master, `gh pr merge`,
#    and `git push` to main/master. Changes go in through a PR.
# 3. Block bulk staging/commit.
# 4. Before `gh pr create`: fetch and block when the branch is behind origin/<base>.
# Exit 2 = block the tool call; stderr is shown to the model.
# shortcut: matches by regex on the command string and uses the hook's cwd (or `git -C <dir>`), not a `cd` earlier
# in the same command; upgrade to real parsing if compound commands slip through.
in=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$in" 2>/dev/null)
cwd=$(jq -r '.cwd // empty' <<<"$in" 2>/dev/null)
[ -n "$cmd" ] || exit 0
# Ignore text that is data, not commands: heredoc bodies and -m/--message arguments (e.g. commit messages).
cmd=$(awk '
  t != "" { if ($0 == t) t = ""; next }
  { print }
  match($0, /<<-?[[:space:]]*["'"'"']?[A-Za-z_][A-Za-z0-9_]*/) {
    t = substr($0, RSTART, RLENGTH); sub(/^<<-?[[:space:]]*["'"'"']?/, "", t)
  }' <<<"$cmd" | sed -E "s/(-m|--message)(=|[[:space:]]+)(\"[^\"]*\"|'[^']*')/\1 MSG/g")
s='(^|[;&|(][[:space:]]*|[[:space:]])'      # start of a (sub)command
g="${s}git([[:space:]]+-C[[:space:]]+([^[:space:];&|]+))?[[:space:]]+"

dir=${cwd:-.}
if [[ "$cmd" =~ ${g} ]] && [ -n "${BASH_REMATCH[3]}" ]; then dir=${BASH_REMATCH[3]}; fi
git -C "$dir" rev-parse --git-dir >/dev/null 2>&1 || exit 0
branch=$(git -C "$dir" symbolic-ref --short -q HEAD)
protected() { [[ "$1" == main || "$1" == master ]]; }
block() { echo "Blocked: $1 Never merge into main/master yourself: push the branch and open a PR (git push -u origin <branch> && gh pr create), then let the user merge it." >&2; exit 2; }

# 3. Bulk staging/commit: stage the task's files by name (`git add -A|--all|-u|.`, `git commit -a|--all`)
# shortcut: regex on the stripped command, so `echo "git add -A"` is blocked too (accepted); upgrade to real parsing if that bites.
if { [[ "$cmd" =~ ${g}add([^;&|]*) ]] && [[ "${BASH_REMATCH[4]}" =~ (^|[[:space:]])(-A|--all|-u|\.)([[:space:]]|$) ]]; } ||
   { [[ "$cmd" =~ ${g}commit([^;&|]*) ]] && [[ "${BASH_REMATCH[4]}" =~ (^|[[:space:]])(--all|-[a-zA-Z]*a[a-zA-Z]*)([[:space:]]|$) ]]; }; then
  echo "Blocked: bulk staging/commit (git add -A/--all/-u/., git commit -a). Stage the task's files by name (git add -- <file>...)." >&2; exit 2
fi

# 5. Secret scan (gitleaks): `git commit` scans staged changes, `git push` scans commits not on any remote yet.
# Fail closed: no gitleaks → block.
# shortcut: the commit scan sees the index when the hook runs, so `git add f && git commit` in one call misses f;
# the push scan still catches it. Push scans HEAD only, not other refs named in its args; upgrade if that is used.
scan=""
if [[ "$cmd" =~ ${g}commit([[:space:]]|$) ]]; then scan=commit; fi
if [[ "$cmd" =~ ${g}push([[:space:]]|$) ]]; then scan=push; fi
if [ -n "$scan" ]; then
  command -v gitleaks >/dev/null || { echo "Blocked: gitleaks is not installed; it scans for secrets before 'git $scan'. Install it (brew install gitleaks) or ask the user." >&2; exit 2; }
  if [ "$scan" = commit ]; then opts=(--staged --pre-commit); else opts=(--log-opts="HEAD --not --remotes"); fi
  top=$(git -C "$dir" rev-parse --show-toplevel)
  [ -f "$top/.gitleaks.toml" ] || opts+=(--config "$(dirname "$(readlink -f "$0")")/gitleaks.toml")
  if ! out=$(gitleaks git "$dir" "${opts[@]}" --redact --no-banner --no-color -v 2>&1); then
    printf 'Blocked: gitleaks found possible secrets (or failed) before '\''git %s'\'':\n%s\nMove secrets to env vars or a gitignored .env. If already committed, amend/rewrite those commits before pushing, and rotate the key. Do not bypass this; ask the user if it is a false positive.\n' "$scan" "$out" >&2
    exit 2
  fi
fi

# 2. Merges and pushes into protected branches
if [[ "$cmd" =~ ${s}gh[[:space:]]+pr[[:space:]]+merge ]]; then block "'gh pr merge'."; fi
if [[ "$cmd" =~ ${g}merge([[:space:]]|$) ]] && ! [[ "$cmd" =~ merge[[:space:]]+--(abort|quit) ]] && protected "$branch"; then
  block "'git merge' while on '$branch'."
fi
if [[ "$cmd" =~ ${g}push([^;&|]*) ]]; then
  args=${BASH_REMATCH[4]}
  if [[ "$args" =~ (^|[[:space:]:+])(main|master)([[:space:]]|$) ]]; then block "'git push' to main/master."; fi
  # bare `git push` / `git push origin` / `git push origin HEAD` while on a protected branch
  if protected "$branch" && { [[ "$args" =~ (^|[[:space:]])HEAD([[:space:]:]|$) ]] || ! [[ "$args" =~ [[:space:]][^-[:space:]][^[:space:]]*[[:space:]]+[^-[:space:]] ]]; }; then
    block "'git push' while on '$branch'."
  fi
fi

# 1. Fetch + rebase before creating a branch
if [[ "$cmd" =~ ${g}(checkout[[:space:]]+-[bB]|switch[[:space:]]+(-[cC]|--create))([[:space:]]|$) ]]; then
  git -C "$dir" remote | grep -q . || exit 0            # no remote: nothing to fetch
  if ! out=$(git -C "$dir" fetch --quiet 2>&1); then
    echo "Blocked: 'git fetch' failed before creating a branch: $out. Fix access or ask the user." >&2; exit 2
  fi
  if git -C "$dir" rev-parse -q --verify '@{u}' >/dev/null 2>&1; then
    if ! out=$(git -C "$dir" rebase --autostash --quiet '@{u}' 2>&1); then
      git -C "$dir" rebase --abort >/dev/null 2>&1
      echo "Blocked: 'git rebase @{u}' on '$branch' failed (aborted, working tree restored): $out. Resolve with the user before creating the branch." >&2; exit 2
    fi
  fi
fi

# 4. Before `gh pr create`: fetch; block when the branch is behind origin/<base>.
# Block, not auto-rebase: after a squash merge only the new commits should be replayed (rebase --onto), which needs judgment.
if [[ "$cmd" =~ ${s}gh[[:space:]]+pr[[:space:]]+create([^;&|]*) ]]; then
  args=${BASH_REMATCH[2]}
  git -C "$dir" remote get-url origin >/dev/null 2>&1 || exit 0
  if ! out=$(git -C "$dir" fetch --quiet origin 2>&1); then
    echo "Blocked: 'git fetch' failed before 'gh pr create': $out. Fix access or ask the user." >&2; exit 2
  fi
  if [[ "$args" =~ (^|[[:space:]])(--base|-B)(=|[[:space:]]+)([^[:space:]]+) ]]; then base=${BASH_REMATCH[4]//[\"\']/}
  else base=$(git -C "$dir" symbolic-ref -q --short refs/remotes/origin/HEAD); base=${base#origin/}; base=${base:-main}; fi
  if git -C "$dir" rev-parse -q --verify "origin/$base" >/dev/null &&
     ! git -C "$dir" merge-base --is-ancestor "origin/$base" HEAD; then
    echo "Blocked: '$branch' is behind origin/$base. Rebase onto origin/$base first (if $base squash-merged earlier commits of this branch: git rebase --onto origin/$base <last commit already in $base>), check tests, push with --force-with-lease, then 'gh pr create'." >&2; exit 2
  fi
fi
exit 0
