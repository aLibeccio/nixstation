#!/usr/bin/env python3
import json
import os
import re
import sys


# Environment-boundary guard: deny any guarded tool call whose text matches a
# local deny-pattern list. The pattern list lives OUTSIDE this repo (it holds
# machine-/employer-specific infrastructure identifiers) and is read at call
# time from PATTERNS_FILE. Deliberately NO bypass env var (unlike
# workflow-guards): bypassing requires editing settings.json or the pattern
# file by hand.
#
# Fail modes:
# - Malformed hook event on stdin  -> allow (a broken harness must not brick Bash).
# - Pattern file missing/empty/bad -> DENY EVERYTHING guarded (fail-closed):
#   a boundary guard that silently stops guarding is worse than a loud stop.
PATTERNS_FILE = os.path.expanduser("~/.claude/hooks/prod-guard-patterns.txt")

REASON = (
    "prod-guard: this command matches a forbidden pattern — the prod "
    "environment is off-limits by policy; only the test environment is "
    "allowed（禁碰 prod,只许 test;模式清单: {file}）. Matched: {pat}. "
    "If this command only MENTIONS the token as text (grep pattern / report "
    "content / subagent brief), redo it with the dedicated Read/Grep/Write "
    "tools instead of Bash — do NOT rewrite, split, or encode the string to "
    "get past this guard; that counts as bypassing."
)

FAIL_CLOSED_REASON = (
    "prod-guard: pattern file missing or invalid ({file}) — failing closed: "
    "all guarded tool calls are denied until it is restored"
    "（守卫模式清单缺失/非法,已 fail-closed;请恢复该文件后重试）. Detail: {err}"
)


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


def load_patterns():
    with open(PATTERNS_FILE, encoding="utf-8") as fh:
        lines = [line.strip() for line in fh]
    specs = [line for line in lines if line and not line.startswith("#")]
    return [re.compile(spec) for spec in specs]


def main():
    event = json.load(sys.stdin)
    tool_input = event.get("tool_input")

    if event.get("tool_name") == "Bash":
        text = tool_input.get("command") if isinstance(tool_input, dict) else None
        if not isinstance(text, str) or not text:
            return
    else:
        # Only reached for tools the registered matcher routes here (e.g.
        # mcp__kubernetes__*): scan the whole serialized input.
        text = json.dumps(tool_input, ensure_ascii=False)

    try:
        patterns = load_patterns()
        if not patterns:
            raise ValueError("pattern file has no active patterns")
    except Exception as exc:  # fail-closed: guard integrity over convenience
        deny(FAIL_CLOSED_REASON.format(file=PATTERNS_FILE, err=exc))
        return

    for pattern in patterns:
        if pattern.search(text):
            deny(REASON.format(file=PATTERNS_FILE, pat=pattern.pattern))
            return


if __name__ == "__main__":
    try:
        main()
    except Exception:
        sys.exit(0)
