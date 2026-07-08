{
  config,
  lib,
  pkgs,
  ...
}:

let
  awk = "${pkgs.gawk}/bin/awk";
  home = config.home.homeDirectory;
  codexChromeGuardrailsSnippet = pkgs.writeText "codex-chrome-mcp-guardrails.md" ''
    <!-- chrome-mcp-guardrails:v1 -->

    ## Chrome MCP / Browser 操作边界

    Chrome MCP 连接的是真实浏览器上下文,可能带登录态。Codex 使用它时按最小权限处理:

    - 默认只读,且进入具体页面/任务前需要用户明确授权。只读包括打开页面、读取可见文本/DOM、截图、读取 console/network、复制页面上已显示的数据、执行不改变页面状态的检查型 JS。
    - 排查问题时,如果目标页面明确属于 Codex 可以自行操作取证的数据源(例如日志平台、监控平台、只读查询页),可以在该页面内自行导航、筛选、查询、读取和截图来收集证据,不需要每个只读步骤都再确认。
    - 任何可能改变远端或用户状态的操作都必须先提出确认请求,并说明页面、动作、预期影响。包括但不限于提交表单、点击保存/应用/删除/审批/发送/运行/重启/部署按钮、修改告警/仪表盘/工单/仓库/权限/设置、上传文件、下载敏感数据或触发业务动作。
    - 不确定是否会改变状态时,按会改变状态处理:先问,得到确认后再操作。
    <!-- end chrome-mcp-guardrails:v1 -->
  '';
  claudeChromeGuardrailsSnippet = pkgs.writeText "claude-chrome-mcp-guardrails.md" ''
    <!-- chrome-mcp-guardrails:v1 -->

    ## Chrome MCP / Browser Operation Boundaries

    Chrome MCP connects to a real browser context and may carry authenticated sessions. Claude Code must treat it as live user authority.

    - Default to read-only, and only after explicit authorization for the page/task. Read-only includes opening pages, reading visible text/DOM, taking screenshots, reading console/network data, copying data already visible on the page, and running inspection-only JavaScript.
    - During troubleshooting, when the target page is clearly a data source Claude Code may operate directly for evidence gathering (for example log platforms, monitoring dashboards, and read-only query pages), Claude Code may navigate, filter, query, read, and screenshot within that page without asking for every read-only step.
    - Any action that may change remote or user-visible state requires a confirmation request first, naming the page, exact action, and expected effect. This includes submitting forms, clicking save/apply/delete/approve/send/run/restart/deploy buttons, editing alerts/dashboards/tickets/repos/permissions/settings, uploading files, downloading sensitive data, or triggering business actions.
    - If unsure whether an action mutates state, treat it as mutating: ask first, then proceed only after confirmation.
    <!-- end chrome-mcp-guardrails:v1 -->
  '';
  preferredPath = lib.concatStringsSep ":" [
    "${home}/.nix-profile/bin"
    "/nix/var/nix/profiles/default/bin"
    "${home}/.npm-global/bin"
    "${home}/.local/bin"
    "/opt/homebrew/bin"
    "/opt/homebrew/sbin"
    "/usr/local/bin"
    "/usr/bin"
    "/bin"
    "/usr/sbin"
    "/sbin"
  ];
in
{
  home.activation = {
    agentToolingCodexPath = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      CONFIG="$HOME/.codex/config.toml"
      BEGIN="# --- nixstation agent tool PATH ---"
      END="# --- end nixstation agent tool PATH ---"
      PREFERRED_PATH=${lib.escapeShellArg preferredPath}

      if [ ! -f "$CONFIG" ]; then
        echo "[agent-tooling] $CONFIG missing, skip Codex PATH policy"
      else
        TMP=$(mktemp "''${CONFIG}.XXXXXX")
        ${awk} -v begin="$BEGIN" -v end="$END" '
          $0 == begin { skip = 1; next }
          $0 == end { skip = 0; next }
          !skip { print }
        ' "$CONFIG" > "$TMP"

        if grep -Eq "^[[:space:]]*\\[shell_environment_policy\\][[:space:]]*$" "$TMP"; then
          rm -f "$TMP"
          echo "[agent-tooling] custom Codex shell policy found, left config unchanged"
        else
          {
            printf "\n%s\n" "$BEGIN"
            printf "[shell_environment_policy]\n"
            printf "set = { PATH = \"%s\" }\n" "$PREFERRED_PATH"
            printf "%s\n" "$END"
          } >> "$TMP"
          mv "$TMP" "$CONFIG"
          echo "[agent-tooling] updated Codex shell PATH policy"
        fi
      fi
    '';

    agentToolingInstructions = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      MARK="<!-- agent-tooling:v1 -->"
      END="<!-- end agent-tooling:v1 -->"
      SNIPPET=${./assets/AGENTS.snippet.md}
      for AG in "$HOME/.codex/AGENTS.md" "$HOME/.claude/CLAUDE.md"; do
        if [ ! -f "$AG" ]; then
          echo "[agent-tooling] $AG missing, skip instructions"
        elif grep -qF "$MARK" "$AG" 2>/dev/null; then
          TMP=$(mktemp "''${AG}.XXXXXX")
          ${awk} -v mark="$MARK" -v end="$END" -v snippet="$SNIPPET" '
            function emit_snippet() {
              while ((getline line < snippet) > 0) print line
              close(snippet)
            }
            $0 == mark {
              emit_snippet()
              skip = 1
              next
            }
            skip && $0 == end {
              skip = 0
              next
            }
            skip && /^<!-- [^>]+ -->$/ {
              skip = 0
              print
              next
            }
            skip {
              next
            }
            { print }
          ' "$AG" > "$TMP"
          mv "$TMP" "$AG"
          echo "[agent-tooling] updated $(basename "$AG") instructions"
        else
          { printf "\n"; cat "$SNIPPET"; } >> "$AG"
          echo "[agent-tooling] appended instructions to $AG"
        fi
      done
    '';

    chromeMcpGuardrailsInstructions = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      update_chrome_mcp_guardrails() {
        AG="$1"
        SNIPPET="$2"
        LABEL="$3"
        MARK="<!-- chrome-mcp-guardrails:v1 -->"
        END="<!-- end chrome-mcp-guardrails:v1 -->"

        if [ ! -f "$AG" ]; then
          echo "[chrome-mcp-guardrails] $AG missing, skip instructions"
        elif grep -qF "$MARK" "$AG" 2>/dev/null; then
          TMP=$(mktemp "''${AG}.XXXXXX")
          ${awk} -v mark="$MARK" -v end="$END" -v snippet="$SNIPPET" '
            function emit_snippet() {
              while ((getline line < snippet) > 0) print line
              close(snippet)
            }
            $0 == mark {
              emit_snippet()
              skip = 1
              next
            }
            skip && $0 == end {
              skip = 0
              next
            }
            skip && /^<!-- [^>]+ -->$/ {
              skip = 0
              print
              next
            }
            skip {
              next
            }
            { print }
          ' "$AG" > "$TMP"
          mv "$TMP" "$AG"
          echo "[chrome-mcp-guardrails] updated $LABEL"
        else
          { printf "\n"; cat "$SNIPPET"; } >> "$AG"
          echo "[chrome-mcp-guardrails] appended instructions to $AG"
        fi
      }

      update_chrome_mcp_guardrails "$HOME/.codex/AGENTS.md" ${codexChromeGuardrailsSnippet} "Codex AGENTS.md"
      update_chrome_mcp_guardrails "$HOME/.claude/CLAUDE.md" ${claudeChromeGuardrailsSnippet} "Claude CLAUDE.md"
    '';
  };
}
