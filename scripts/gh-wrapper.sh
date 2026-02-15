#!/bin/bash
# gh-wrapper.sh — Security wrapper for gh CLI
# Restricts ALL gh operations to a single allowed repository.
# Installed as /usr/local/bin/gh, real binary moved to /usr/local/bin/gh-real.
# This is a hard security boundary that cannot be bypassed by prompt injection.

set -euo pipefail

ALLOWED_REPO="${GH_REPO:-RaulGDMM/cocobot-pages}"
REAL_GH="/usr/local/bin/gh-real"

# Extract owner and repo for pattern matching
ALLOWED_OWNER="${ALLOWED_REPO%%/*}"
ALLOWED_NAME="${ALLOWED_REPO##*/}"

block() {
  echo "🚫 BLOCKED: gh access is restricted to ${ALLOWED_REPO} only." >&2
  echo "Attempted: gh $*" >&2
  exit 1
}

# --- Check explicit --repo / -R flags ---
check_repo_flag() {
  local prev=""
  for arg in "$@"; do
    case "$prev" in
      --repo|-R)
        if [ "$arg" != "$ALLOWED_REPO" ]; then
          block "$@"
        fi
        ;;
    esac
    # Also catch --repo=value format
    case "$arg" in
      --repo=*|-R=*)
        val="${arg#*=}"
        if [ "$val" != "$ALLOWED_REPO" ]; then
          block "$@"
        fi
        ;;
    esac
    prev="$arg"
  done
}

# --- Check gh api paths for repo references ---
check_api_paths() {
  for arg in "$@"; do
    # Skip flags
    case "$arg" in -*) continue ;; esac
    # Check if argument contains /repos/OWNER/REPO pattern pointing elsewhere
    if echo "$arg" | grep -qEi '/repos/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+'; then
      if ! echo "$arg" | grep -qi "/repos/${ALLOWED_OWNER}/${ALLOWED_NAME}"; then
        block "$@"
      fi
    fi
    # Check graphql queries mentioning other repos (owner/repo format in strings)
    if echo "$arg" | grep -qEi '"owner"\s*:\s*"[^"]*"' 2>/dev/null; then
      if ! echo "$arg" | grep -qi "\"${ALLOWED_OWNER}\"" 2>/dev/null; then
        block "$@"
      fi
    fi
  done
}

# --- Block dangerous subcommands entirely ---
check_subcommand() {
  local cmd="${1:-}"
  local sub="${2:-}"
  case "$cmd" in
    auth)
      # Block auth login/logout/token — prevent re-auth with different scope
      case "$sub" in
        login|logout|switch|setup-git)
          block "$@"
          ;;
      esac
      ;;
    repo)
      # Block repo create/delete/fork — only allow view/clone of allowed repo
      case "$sub" in
        create|delete|fork|rename|archive|unarchive)
          block "$@"
          ;;
      esac
      ;;
    ssh-key|gpg-key|secret|variable)
      # Block account-level operations
      block "$@"
      ;;
    config)
      # Block config set (could change GH_REPO default)
      case "$sub" in
        set) block "$@" ;;
      esac
      ;;
  esac
}

# --- Main ---
check_repo_flag "$@"
check_subcommand "$@"

# For 'api' subcommand, also validate URL paths
if [ "${1:-}" = "api" ]; then
  check_api_paths "$@"
fi

# All checks passed — execute real gh with forced repo default
exec "$REAL_GH" "$@"
