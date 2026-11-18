#!/usr/bin/env bash
# Tests for hooks/resource-guard.sh. Self-contained: temp HOME, stub df/docker on PATH (no real Docker).
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
hook="$root/hooks/resource-guard.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"; mkdir -p "$HOME" "$tmp/bin"
export STUB_ROOT=/stub/dockerroot
cat > "$tmp/bin/df" <<'EOF'
#!/bin/sh
[ -n "$DF_FAIL" ] && exit 1
for a; do p=$a; done
if [ "$p" = "$HOME" ]; then size=$DF_HOME_SIZE avail=$DF_HOME_AVAIL; else size=$DF_ROOT_SIZE avail=$DF_ROOT_AVAIL; fi
if [ "$1" = -h ]; then echo "Filesystem Size Used Avail"; echo "DFH-LINE $p"; else echo "Filesystem 1K-blocks Used Available"; echo "stubfs $size 0 $avail 50% /mnt"; fi
EOF
cat > "$tmp/bin/docker" <<'EOF'
#!/bin/sh
case "$1" in
  info) [ -n "$DOCKER_INFO_FAIL" ] && exit 1; echo "$STUB_ROOT" ;;
  system) echo "DOCKER-SYSTEM-DF" ;;
esac
EOF
chmod +x "$tmp/bin/df" "$tmp/bin/docker"
export PATH="$tmp/bin:$PATH"
kb() { echo $(( $1 * 1048576 )); }
export DF_ROOT_SIZE=$(kb 1000) DF_HOME_SIZE=$(kb 1000)   # 10% reserve = 100 GB
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
run() { # cmd -> sets out (stdout+stderr), rc
  out=$(jq -n --arg c "$1" '{tool_input:{command:$c}}' | "$hook" 2>&1); rc=$?
}
blocked() { run "$2"; [ $rc = 2 ] && ok "$1" || bad "$1 (rc=$rc): $2"; }
allowed() { run "$2"; [ $rc = 0 ] && [ -z "$out" ] && ok "$1" || bad "$1 (rc=$rc out=$out): $2"; }
free() { export DF_ROOT_AVAIL=$(kb "$1") DF_HOME_AVAIL=$(kb "${2:-$1}"); }

# --- build-class blocked below 30 GB (docker disk); run-class threshold (100 GB) is irrelevant here
free 20
for c in "docker build ." "docker buildx build -t x ." "docker pull ubuntu" "docker compose -f a.yml build" \
  "docker compose up -d --build" "docker-compose up --build" "docker-compose -f a.yml up -d --build web" \
  "sudo docker build ." "time docker build ." "FOO=1 BAR=2 docker pull x" "cd app && docker build ." \
  "echo hi; docker pull x" "ls | docker build -" "true && sudo time FOO=x docker build ." \
  "docker build -t x . 2>&1 | tail -3" "cd a &&
docker build ."; do
  blocked "build blocked" "$c"
done
blocked "compose build" "docker compose build"
blocked "compose -f build" "docker compose -f a.yml build"
blocked "docker-compose build" "docker-compose build"
blocked "compose up --build" "docker compose up --build"
blocked "compose up --build is build-class" "docker compose -f x.yml up --build"
free 50
blocked "compose -p x up -d is run-class" "docker compose -p x up -d"
free 20
# --- build-class on $HOME disk
free 100 20
for c in "pip install torch" "pip3 install tensorflow" "python -m pip install jax" "python3 -m pip install --upgrade torch==2.1" \
  "uv pip install jax[cuda]" "pip install -U numpy torch" "huggingface-cli download org/model" "hf download org/model" \
  "git lfs pull" "sudo pip install tensorflow>=2" "cd x && git lfs pull" \
  'pip install "torch>=2"' "pip install 'torch>=2'" "pip install 'jax[cuda]'" 'pip install "jax[cuda]"' \
  'pip install "tensorflow==2.15"' "uv pip install 'tensorflow==2.15'" 'pip install numpy "torch>=2" requests'; do
  blocked "home build blocked" "$c"
done
# docker disk is full but irrelevant for home-disk commands, and vice versa
free 5 100
allowed "pip uses HOME disk, not docker disk" "pip install torch"
free 100 5
allowed "docker build uses docker disk, not HOME" "docker build ."
blocked "git lfs uses HOME disk" "git lfs pull"

# --- run-class: threshold max(10% of 1000 GB, 10) = 100 GB
free 50
for c in "docker run ubuntu" "docker compose up -d" "docker-compose up" "docker compose -f a.yml up web" "sudo docker run -it x" "cd a && docker run x" \
  "docker compose -f x.yml up" "docker compose -p proj --profile dev up" "docker compose --project-name=p up"; do
  blocked "run blocked" "$c"
done
free 100; allowed "run boundary free==reserve" "docker run ubuntu"
export DF_ROOT_AVAIL=$(( $(kb 100) - 1 )); blocked "run just below reserve" "docker run ubuntu"
free 40; allowed "build ok at 40GB" "docker build ."
export DF_ROOT_SIZE=$(kb 50); free 8; blocked "reserve floor 10 GB blocks at 8" "docker run x"
free 10; allowed "reserve floor boundary 10" "docker run x"
export DF_ROOT_SIZE=$(kb 1000)
free 12; RG_RESERVE_GB=15 blocked "RG_RESERVE_GB override" "docker run x"
free 25; RG_WARN_GB=20 allowed "RG_WARN_GB override allows" "docker build ."
free 25; RG_WARN_GB=26 blocked "RG_WARN_GB override blocks" "docker build ."
free 30; allowed "build boundary free==warn" "docker build ."
export DF_ROOT_AVAIL=$(( $(kb 30) - 1 )); blocked "build just below warn" "docker build ."
# docker info failure falls back (docker disk, not HOME)
free 5 100; DOCKER_INFO_FAIL=1 blocked "docker info fails -> fallback disk" "docker pull x"

# --- allow-list: never block these even on a full disk
free 0 0
for c in "docker ps" "docker images" "docker rm abc" "docker compose ps" "docker compose config" "docker-compose ps" \
  "docker build --help" "docker run --help" 'echo "docker build"' 'grep "docker pull" notes.md' 'git commit -m "docker run x"' \
  "pip install requests" "pip install -r requirements.txt" "pip install torchvision" "pip install pytorch-lightning" \
  "pip install torchvision pytorch-lightning" "pip install jaxlib" "pip install tensorflow-hub" "huggingface-cli login" \
  "git lfs ls-files" "cat Dockerfile" "docker logs x" "docker compose logs up.yml" "ls" 'echo "a; docker pull x"' \
  "git commit -m 'docker pull'" "cat <<EOF
docker build .
EOF" "docker stop x" "docker system df" "hf auth login" "pip list" \
  'pip install "torchvision>=1"' "pip install 'pytorch-lightning'" 'pip install "torch-audio"' "pip install 'jaxlib'" \
  'echo "pip install torch"' 'git commit -m "pip install torch"' "echo 'pip install \"torch>=2\"'" 'echo "torch>=2"' \
  "docker compose stop up" "docker compose run web up" "docker compose -p up ps" "docker compose --profile up ps" \
  "docker-compose logs up" "docker compose exec build sh" "docker compose logs build" "docker compose logs -f build" \
  "docker compose exec web build" "docker compose -p build ps" "docker compose --profile build ps" \
  "docker compose logs pull" "docker compose exec up sh" "docker compose exec pull sh" \
  "docker compose logs --tail 5 build" "pip install \"torch>=2'"; do
  allowed "allowed" "$c"
done
# --- failure modes allow
free 0 0
DF_FAIL=1 allowed "df failure allows" "docker build ."
out=$(echo 'not json' | "$hook" 2>&1); rc=$?; [ $rc = 0 ] && [ -z "$out" ] && ok "bad stdin" || bad "bad stdin"
out=$(echo '{}' | "$hook" 2>&1); rc=$?; [ $rc = 0 ] && [ -z "$out" ] && ok "empty command" || bad "empty command"
# thresholds come only from the hook's environment, not from the command string
free 20; blocked "inline RG_WARN_GB in command ignored" "RG_WARN_GB=1 docker build ."

# --- block message content
free 20 20
run "docker build ."
for n in "build-class" "Free 20.0 GB < threshold 30.0 GB" "DFH-LINE $STUB_ROOT" "DOCKER-SYSTEM-DF" \
  "Stop and report blocked; the Execute session checks the Resource budget (/cost-estimate) and asks the user (Checkpoint C). Do not retry or work around."; do
  case "$out" in *"$n"*) ok "message has: $n" ;; *) bad "message missing: $n in: $out" ;; esac
done
run "pip install torch"
case "$out" in *"DFH-LINE $HOME"*) ok "home message df line" ;; *) bad "home message df line: $out" ;; esac
free 50; run "docker run x"
case "$out" in *"run-class"*"threshold 100.0 GB"*) ok "run message class/threshold" ;; *) bad "run message: $out" ;; esac

[ $fail = 0 ] && echo "all passed"; exit $fail
