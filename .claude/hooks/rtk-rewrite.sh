#!/bin/bash
# PreToolUse (Bash): hand the command to rtk's own Claude Code hook.
#
# `rtk hook claude` is exactly the hook `rtk init` registers (rtk-ai/rtk,
# src/hooks/constants.rs: matcher "Bash", command "rtk hook claude"). It reads
# the tool call on stdin and, when rtk has a compressed equivalent, rewrites
# the command (e.g. `git status` -> `rtk git status`). It checks this project's
# permission deny rules itself before rewriting.
#
# When rtk is not installed (a local PC without it, or a cloud session whose
# install failed) this exits 0 with no output, so the command runs unchanged.

if command -v rtk >/dev/null 2>&1; then
  exec rtk hook claude
elif [ -x "$HOME/.local/bin/rtk" ]; then
  exec "$HOME/.local/bin/rtk" hook claude
fi
exit 0
