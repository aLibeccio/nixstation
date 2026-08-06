{
  config,
  lib,
  pkgs,
  ...
}:

let
  awk = "${pkgs.gawk}/bin/awk";
  home = config.home.homeDirectory;
  agentBrowser =
    if pkgs.stdenv.hostPlatform.system == "aarch64-darwin" then
      pkgs.stdenvNoCC.mkDerivation {
        pname = "agent-browser";
        version = "0.33.2";
        src = pkgs.fetchFromGitHub {
          owner = "vercel-labs";
          repo = "agent-browser";
          rev = "v0.33.2";
          hash = "sha256-sAWIuHX3cHEpVQBh2WRIJ6zurB0nNza0QmX7k0zM4k0=";
        };
        nativeBinary = pkgs.fetchurl {
          url = "https://github.com/vercel-labs/agent-browser/releases/download/v0.33.2/agent-browser-darwin-arm64";
          hash = "sha256-y7UXkCvKo7emOE/Z8l3SdNo98rtqO6nD6FgG14ITwms=";
        };
        installPhase = ''
          install -Dm755 "$nativeBinary" "$out/bin/agent-browser"
          cp -R skills skill-data "$out/"
        '';
      }
    else
      pkgs.agent-browser;
  codexBrowserAutomationSnippet = pkgs.writeText "codex-browser-automation.md" ''
    <!-- browser-automation:v2 -->

    ## Browser Automation — `agent-browser`

    Codex 需要操作浏览器时,直接使用 `agent-browser` CLI,包括页面导航、表单交互、截图、DOM/console/network 检查、认证页面和 Web E2E 检查。浏览器自动化统一走该 CLI,不配置或调用其他浏览器自动化工具。普通静态资料检索不受此限制。

    - 每个浏览器任务第一次运行前,执行 `agent-browser skills get core`;按需加载 `agent-browser skills get <specialized-skill>`。
    - 核心流程:`agent-browser open <url>` → `agent-browser snapshot -i` → 用 `@eN` ref 执行 `click`/`fill` → 页面变化后重新 snapshot。
    - `agent-browser` 可能连接带登录态的浏览器。默认只读,且进入具体页面/任务前需要用户明确授权。只读包括打开页面、读取可见文本/DOM、截图、读取 console/network、复制页面上已显示的数据、执行不改变页面状态的检查型 JS。
    - 排查问题时,如果目标页面明确属于 Codex 可以自行操作取证的数据源(例如日志平台、监控平台、只读查询页),可以在该页面内自行导航、筛选、查询、读取和截图来收集证据,不需要每个只读步骤都再确认。
    - 任何可能改变远端或用户状态的操作都必须先提出确认请求,并说明页面、动作、预期影响。包括但不限于提交表单、点击保存/应用/删除/审批/发送/运行/重启/部署按钮、修改告警/仪表盘/工单/仓库/权限/设置、上传文件、下载敏感数据或触发业务动作。
    - 不确定是否会改变状态时,按会改变状态处理:先问,得到确认后再操作。
    <!-- end browser-automation:v2 -->
  '';
  claudeBrowserAutomationSnippet = pkgs.writeText "claude-browser-automation.md" ''
    <!-- browser-automation:v2 -->

    ## Browser Automation — `agent-browser`

    For browser operation, Claude Code must use the `agent-browser` CLI, including navigation, form interaction, screenshots, DOM/console/network inspection, authenticated pages, and web E2E checks. All agent-driven browser automation goes through this CLI; do not configure or invoke another browser automation tool. Ordinary static web research is outside this rule.

    - Before the first browser command in each task, run `agent-browser skills get core`; load `agent-browser skills get <specialized-skill>` when applicable.
    - Core workflow: `agent-browser open <url>` → `agent-browser snapshot -i` → use `@eN` refs with `click`/`fill` → re-snapshot after page changes.
    - `agent-browser` may connect to a browser carrying authenticated sessions. Default to read-only, and only after explicit authorization for the page/task. Read-only includes opening pages, reading visible text/DOM, taking screenshots, reading console/network data, copying data already visible on the page, and running inspection-only JavaScript.
    - During troubleshooting, when the target page is clearly a data source Claude Code may operate directly for evidence gathering (for example log platforms, monitoring dashboards, and read-only query pages), Claude Code may navigate, filter, query, read, and screenshot within that page without asking for every read-only step.
    - Any action that may change remote or user-visible state requires a confirmation request first, naming the page, exact action, and expected effect. This includes submitting forms, clicking save/apply/delete/approve/send/run/restart/deploy buttons, editing alerts/dashboards/tickets/repos/permissions/settings, uploading files, downloading sensitive data, or triggering business actions.
    - If unsure whether an action mutates state, treat it as mutating: ask first, then proceed only after confirmation.
    <!-- end browser-automation:v2 -->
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
  home.packages = [ agentBrowser ];

  home.file = {
    ".agents/skills/agent-browser/SKILL.md".source = "${agentBrowser}/skills/agent-browser/SKILL.md";
    ".claude/skills/agent-browser/SKILL.md".source = "${agentBrowser}/skills/agent-browser/SKILL.md";
  };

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

    browserAutomationInstructions = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      update_browser_automation_instructions() {
        AG="$1"
        SNIPPET="$2"
        LABEL="$3"
        MARK="<!-- browser-automation:v2 -->"
        END="<!-- end browser-automation:v2 -->"
        LEGACY_MARK="<!-- chrome-mcp-guardrails:v1 -->"
        LEGACY_END="<!-- end chrome-mcp-guardrails:v1 -->"

        if [ ! -f "$AG" ]; then
          echo "[browser-automation] $AG missing, skip instructions"
        elif grep -qF "$MARK" "$AG" 2>/dev/null || grep -qF "$LEGACY_MARK" "$AG" 2>/dev/null; then
          TMP=$(mktemp "''${AG}.XXXXXX")
          ${awk} -v mark="$MARK" -v end="$END" -v legacy_mark="$LEGACY_MARK" -v legacy_end="$LEGACY_END" -v snippet="$SNIPPET" '
            function emit_snippet() {
              while ((getline line < snippet) > 0) print line
              close(snippet)
            }
            $0 == mark || $0 == legacy_mark {
              emit_snippet()
              skip = 1
              next
            }
            skip && ($0 == end || $0 == legacy_end) {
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
          echo "[browser-automation] updated $LABEL"
        else
          { printf "\n"; cat "$SNIPPET"; } >> "$AG"
          echo "[browser-automation] appended instructions to $AG"
        fi
      }

      update_browser_automation_instructions "$HOME/.codex/AGENTS.md" ${codexBrowserAutomationSnippet} "Codex AGENTS.md"
      update_browser_automation_instructions "$HOME/.claude/CLAUDE.md" ${claudeBrowserAutomationSnippet} "Claude CLAUDE.md"
    '';
  };
}
