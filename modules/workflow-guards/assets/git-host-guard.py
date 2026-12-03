#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys


# 只匹配「命令位置」的 gh/glab(行首或 ; & | ` $( 之后),避免把字符串数据里的
# 提及(printf/echo/heredoc 内容)误判成真实调用。
_CMD_POS = r"(?:^|[;&|`]|\$\()\s*"
# `gh api` / `glab api` 不在名单里:它们带显式 endpoint、不从 cwd 推断仓库,
# 且 `glab api` 正是 SSH 漂移时的官方 fallback。
RX_GH = re.compile(_CMD_POS + r"(?:rtk\s+)?gh\s+(?:pr|issue|repo|release|workflow|run)\b", re.MULTILINE)
RX_GLAB = re.compile(_CMD_POS + r"(?:rtk\s+)?glab\s+(?:mr|issue|repo|ci|release)\b", re.MULTILINE)


def deny(reason):
    print(
        json.dumps(
            {
                "hookSpecificOutput": {
                    "hookEventName": "PreToolUse",
                    "permissionDecision": "deny",
                    "permissionDecisionReason": reason,
                }
            },
            ensure_ascii=False,
            separators=(",", ":"),
        )
    )


def main():
    if os.environ.get("GIT_HOST_GUARD_OFF") == "1":
        return

    event = json.load(sys.stdin)
    if event.get("tool_name") != "Bash":
        return

    tool_input = event.get("tool_input")
    if not isinstance(tool_input, dict):
        return

    command = tool_input.get("command")
    if not isinstance(command, str) or not command:
        return

    gh_match = RX_GH.search(command)
    glab_match = RX_GLAB.search(command)
    if not gh_match and not glab_match:
        return

    cwd = event.get("cwd")
    if not isinstance(cwd, str) or not cwd:
        return

    result = subprocess.run(
        ["git", "-C", cwd, "remote", "get-url", "origin"],
        timeout=2,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        return

    origin = result.stdout.strip()
    if not origin:
        return

    origin_lc = origin.lower()
    if "gitlab" in origin_lc and gh_match:
        deny(
            "Origin is GitLab ({}) — use glab, never gh. If glab hits SSH host→IP drift: fall back to `glab api ...` or a temporary HTTPS remote. (Bypass: GIT_HOST_GUARD_OFF=1)".format(
                origin
            )
        )
    elif "github.com" in origin_lc and glab_match:
        deny(
            "Origin is GitHub ({}) — use gh, not glab. (Bypass: GIT_HOST_GUARD_OFF=1)".format(
                origin
            )
        )


if __name__ == "__main__":
    try:
        main()
    except Exception:
        sys.exit(0)
