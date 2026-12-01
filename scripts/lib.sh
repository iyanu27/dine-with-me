#!/usr/bin/env bash
# Shared helpers. Source it, don't run it.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT
export TF_DIR="$REPO_ROOT/terraform"
export GITHUB_REPO="iyanu27/dine-with-me"
# An amd64 default platform breaks local Docker on Apple silicon; set it per build instead.
unset DOCKER_DEFAULT_PLATFORM

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok() { printf '\033[1;32m✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!\033[0m %s\n' "$*"; }
die() {
  printf '\033[1;31m✗\033[0m %s\n' "$*" >&2
  exit 1
}

require() {
  for tool in "$@"; do
    command -v "$tool" >/dev/null 2>&1 || die "missing tool: $tool (run: make check)"
  done
}

tf_out() { terraform -chdir="$TF_DIR" output -raw "$1"; }
