{ config, lib, pkgs, ... }:
# prod-guard: environment-boundary hard guard for Claude Code.
# Denies any Bash / kubernetes-MCP tool call whose text matches a LOCAL
# deny-pattern list (~/.claude/hooks/prod-guard-patterns.txt). The pattern
# list holds machine-specific infrastructure identifiers and is deliberately
# NOT part of this repo — create it per machine; the hook fails closed
# (denies everything guarded) while it is missing.
# Unlike workflow-guards there is NO bypass env var: bypassing requires
# hand-editing settings.json or the pattern file.
let
  py = "${pkgs.python3}/bin/python3";
  jq = "${pkgs.jq}/bin/jq";
in
{
  # Managed Claude hook script (generic; contains no identifiers).
  home.file.".claude/hooks/prod-guard.py".source = ./assets/prod-guard.py;

  home.activation = {
    # Register the prod-guard PreToolUse hook.
    prodGuardClaudeHook = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      CJ="$HOME/.claude/settings.json"
      HOOK="$HOME/.claude/hooks/prod-guard.py"
      CMD="${py} $HOOK"
      if [ ! -f "$CJ" ]; then
        echo "[prod-guard] $CJ 不存在,跳过 PreToolUse hook 注入"
      else
        NEW=$(${jq} --arg cmd "$CMD" '
          .hooks = (.hooks // {})
          | .hooks.PreToolUse = (
              ((.hooks.PreToolUse // []) | map(select(
                ([ (.hooks // [])[]?.command ] | map(select(. != null)) | any(test("prod-guard"))) | not
              )))
              + [ { "matcher": "Bash|mcp__kubernetes__.*", "hooks": [ { "type": "command", "command": $cmd } ] } ]
            )
        ' "$CJ" 2>/dev/null) || NEW=""
        if [ -z "$NEW" ]; then
          echo "[prod-guard] jq 处理失败,保持 settings.json 原样不变"
        elif [ "$NEW" = "$(cat "$CJ")" ]; then
          echo "[prod-guard] prod-guard hook 已是最新,no-op"
        else
          TMP=$(mktemp "''${CJ}.XXXXXX")
          if printf '%s\n' "$NEW" > "$TMP" && [ -s "$TMP" ]; then
            mv "$TMP" "$CJ"
            echo "[prod-guard] 已注入/更新 prod-guard PreToolUse hook"
          else
            rm -f "$TMP"
            echo "[prod-guard] 写 settings.json 失败,原文件不变"
          fi
        fi
      fi

      if [ ! -f "$HOME/.claude/hooks/prod-guard-patterns.txt" ]; then
        echo "[prod-guard] 警告: 模式清单缺失($HOME/.claude/hooks/prod-guard-patterns.txt),hook 将 fail-closed 拒绝所有被守卫调用,请按机器创建"
      fi
    '';
  };
}
