#!/usr/bin/env python3
import json
import os
import shutil
import subprocess
import sys


TOOL_NAMES = {"Write", "Edit", "MultiEdit"}


def run_lint(command, timeout):
    result = subprocess.run(
        command,
        timeout=timeout,
        capture_output=True,
        text=True,
    )
    return result


def main():
    if os.environ.get("SHELL_LINT_OFF") == "1":
        return

    event = json.load(sys.stdin)
    if event.get("tool_name") not in TOOL_NAMES:
        return

    tool_input = event.get("tool_input")
    if not isinstance(tool_input, dict):
        return

    path = tool_input.get("file_path")
    if not isinstance(path, str) or not path.endswith((".sh", ".bash")):
        return
    if not os.path.exists(path):
        return

    findings = []
    bash_result = run_lint(["bash", "-n", path], 10)
    if bash_result.stderr:
        findings.append(bash_result.stderr)

    nix_shellcheck = os.path.expanduser("~/.nix-profile/bin/shellcheck")
    if os.path.isfile(nix_shellcheck) and os.access(nix_shellcheck, os.X_OK):
        shellcheck = nix_shellcheck
    else:
        shellcheck = shutil.which("shellcheck")

    if shellcheck:
        shellcheck_result = run_lint(
            [shellcheck, "-S", "warning", "--format=gcc", path], 20
        )
        if shellcheck_result.stdout:
            findings.append(shellcheck_result.stdout)

    combined = "\n".join(findings).strip()
    if not combined:
        return

    if len(combined) > 2000:
        combined = combined[:2000]

    print(
        json.dumps(
            {
                "hookSpecificOutput": {
                    "hookEventName": "PostToolUse",
                    "additionalContext": "Shell lint findings for {} — fix these NOW (macOS/BSD portability: GNU timeout absent → use gtimeout; ARG_MAX ~1MB → pass big data via file/stdin, never argv):\n{}".format(
                        path, combined
                    ),
                }
            },
            ensure_ascii=False,
            separators=(",", ":"),
        )
    )


if __name__ == "__main__":
    try:
        main()
    except Exception:
        sys.exit(0)
