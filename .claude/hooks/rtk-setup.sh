#!/bin/bash
# SessionStart: install rtk (https://github.com/rtk-ai/rtk) in cloud sessions.
#
# rtk is a CLI proxy that compresses shell-command output before the model
# reads it. The rewrite itself is done by .claude/hooks/rtk-rewrite.sh on
# PreToolUse; this script only makes sure the binary exists.
#
# - Runs only in Claude Code cloud sessions (CLAUDE_CODE_REMOTE=true). On a
#   local PC, install rtk yourself (Windows: `winget install rtk-ai.rtk`).
# - Uses rtk's official installer, which verifies the SHA-256 checksum of the
#   release it downloads and puts the binary in ~/.local/bin.
# - Never blocks a session: every failure prints one line and exits 0.
#   Set RTK_VERSION=vX.Y.Z in the environment to pin a release.

[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0

rtk_bin() {
  command -v rtk 2>/dev/null && return 0
  [ -x "$HOME/.local/bin/rtk" ] && echo "$HOME/.local/bin/rtk" && return 0
  return 1
}

if RTK="$(rtk_bin)"; then
  exit 0
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "[rtk] not installed: curl is missing. Shell output is not compressed this session."
  exit 0
fi

INSTALLER_URL="https://raw.githubusercontent.com/rtk-ai/rtk/refs/heads/master/install.sh"
LOG="${TMPDIR:-/tmp}/rtk-install.log"

if timeout 60 sh -c "curl -fsSL '$INSTALLER_URL' | sh" >"$LOG" 2>&1 && RTK="$(rtk_bin)"; then
  echo "[rtk] installed $("$RTK" --version 2>/dev/null): shell output is compressed this session."
else
  echo "[rtk] install failed (see $LOG). Shell output is not compressed this session; nothing else is affected."
fi
exit 0
