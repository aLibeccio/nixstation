{ config, lib, pkgs, ... }:
# workflow-guards: prevent common agent workflow mistakes in Claude hooks.
# Set GIT_HOST_GUARD_OFF=1 or SHELL_LINT_OFF=1 to bypass individual hooks.
let
  py = "${pkgs.python3}/bin/python3";
  jq = "${pkgs.jq}/bin/jq";
in
{
  # Managed Claude hooks.
  home.file.".claude/hooks/git-host-guard.py".source = ./assets/git-host-guard.py;
  home.file.".claude/hooks/shell-lint-post.py".source = ./assets/shell-lint-post.py;

  home.activation = {
    # Register Claude workflow guard hooks.
    workflowGuardsClaudeHooks = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      CJ="$HOME/.claude/settings.json"
      GIT_HOOK="$HOME/.claude/hooks/git-host-guard.py"
      SHELL_HOOK="$HOME/.claude/hooks/shell-lint-post.py"
      GIT_CMD="${py} $GIT_HOOK"
      SHELL_CMD="${py} $SHELL_HOOK"
      if [ ! -f "$CJ" ]; then
        echo "[workflow-guards] $CJ 不存在,跳过 PreToolUse/PostToolUse hook 注入"
      else
        NEW=$(${jq} --arg git_cmd "$GIT_CMD" --arg shell_cmd "$SHELL_CMD" '
          .hooks = (.hooks // {})
          | .hooks.PreToolUse = (
              ((.hooks.PreToolUse // []) | map(select(
                ([ (.hooks // [])[]?.command ] | map(select(. != null)) | any(test("git-host-guard"))) | not
              )))
              + [ { "matcher": "Bash", "hooks": [ { "type": "command", "command": $git_cmd } ] } ]
            )
          | .hooks.PostToolUse = (
              ((.hooks.PostToolUse // []) | map(select(
                ([ (.hooks // [])[]?.command ] | map(select(. != null)) | any(test("shell-lint-post"))) | not
              )))
              + [ { "matcher": "Edit|Write|MultiEdit", "hooks": [ { "type": "command", "command": $shell_cmd } ] } ]
            )
        ' "$CJ" 2>/dev/null) || NEW=""
        if [ -z "$NEW" ]; then
          echo "[workflow-guards] jq 处理失败,保持 settings.json 原样不变"
        elif [ "$NEW" = "$(cat "$CJ")" ]; then
          echo "[workflow-guards] Claude workflow guard hooks 已是最新,no-op"
        else
          TMP=$(mktemp "''${CJ}.XXXXXX")
          if printf '%s\n' "$NEW" > "$TMP" && [ -s "$TMP" ]; then
            mv "$TMP" "$CJ"
            echo "[workflow-guards] 已注入/更新 Claude workflow guard hooks"
          else
            rm -f "$TMP"
            echo "[workflow-guards] 写 settings.json 失败,原文件不变"
          fi
        fi
      fi
    '';
  };
}
