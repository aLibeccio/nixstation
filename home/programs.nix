{ pkgs, ... }:
{
  # ── git:声明式管理 ~/.gitconfig ──
  programs.git = {
    enable = true;
    # user.name / user.email 不在此写死(各机身份不同),由本地 ~/.gitconfig 提供。
    settings = {
      alias = {
        st = "status";
        co = "checkout";
        br = "branch";
        lg = "log --oneline --graph --decorate --all";
      };
      init.defaultBranch = "main";
      pull.rebase = true;
      push.autoSetupRemote = true; # 首次 push 自动建立 upstream
    };
  };

  # delta:git diff 高亮(新版 home-manager 已从 programs.git.delta 拆为独立模块)
  programs.delta = {
    enable = true;
    enableGitIntegration = true; # 设为 git 的 diff pager(自动启用已弃用,需显式开启)
  };

  # ── gh:保留 git 凭据助手(否则接管 .gitconfig 会让 HTTPS push 失去鉴权) ──
  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = true;
    settings.git_protocol = "https";
  };

  # ── helix:声明式管理 ~/.config/helix/config.toml ──
  programs.helix = {
    enable = true;
    settings = {
      theme = "catppuccin_mocha"; # 改成任意内置主题即可(:theme 可预览)
      editor = {
        line-number = "relative";
        cursorline = true;
        bufferline = "multiple";
        indent-guides.render = true;
        lsp.display-inlay-hints = true;
      };
    };
    # 给 .nix 文件接上 nixd(LSP:补全/跳转/诊断)+ nixfmt(保存自动格式化)
    languages = {
      language-server.nixd.command = "nixd";
      language = [
        {
          name = "nix";
          auto-format = true;
          formatter.command = "nixfmt";
          language-servers = [ "nixd" ];
        }
      ];
    };
  };

  # ── zellij:声明式管理 ~/.config/zellij/config.kdl ──
  programs.zellij = {
    enable = true;
    # 故意不开 enableZshIntegration —— 否则每开终端都自动进 zellij;按需手动敲 `zellij`
    settings = {
      default_shell = "zsh";
      pane_frames = true;
      # theme = "catppuccin-mocha";  # 想要主题再取消注释(用 zellij 内置主题名)
    };
  };

  # ── lazygit:声明式主题(catppuccin mocha)+ delta 分页 + nvim 编辑 ──
  programs.lazygit = {
    enable = true;
    settings = {
      gui = {
        showIcons = true;
        nerdFontsVersion = "3";
        theme = {
          activeBorderColor = [ "#a6e3a1" "bold" ];
          inactiveBorderColor = [ "#a6adc8" ];
          optionsTextColor = [ "#89b4fa" ];
          selectedLineBgColor = [ "#313244" ];
          cherryPickedCommitBgColor = [ "#45475a" ];
          cherryPickedCommitFgColor = [ "#a6e3a1" ];
          unstagedChangesColor = [ "#f38ba8" ];
          defaultFgColor = [ "#cdd6f4" ];
        };
      };
      git.pagers = [
        {
          colorArg = "always";
          pager = "delta --dark --paging=never";
        }
      ];
      os.editPreset = "nvim";
    };
  };

  # ── mise:项目级运行时版本固定(.mise.toml,如 java 8/21);shims 上 PATH ──
  programs.mise = {
    enable = true;
    enableZshIntegration = true;
  };

  # ── tmux:nvim 上 + code agent 下的 IDEA 式分屏;和 zellij 一样按需手动 `tmux`(不自动进) ──
  #    vim-tmux-navigator 让 <C-hjkl> 在 nvim 分屏 ↔ tmux pane 间无缝切换(nvim 侧插件见 home/neovim.nix)。
  programs.tmux = {
    enable = true;
    mouse = true;
    keyMode = "vi";
    baseIndex = 1;
    escapeTime = 0; # nvim/agent 里 Esc 不卡(关键)
    historyLimit = 50000;
    terminal = "tmux-256color";
    plugins = [ pkgs.tmuxPlugins.vim-tmux-navigator ];
    # prefix 保持默认 C-b(不改,避免和 shell 的 C-a=行首冲突;想用 C-a 加 prefix = "C-a";)
    extraConfig = ''
      set -ga terminal-overrides ",*256col*:Tc,xterm-ghostty:Tc" # 真彩色(含 Ghostty)
      set -g renumber-windows on
      set -g focus-events on
      # 分屏保持当前项目目录
      bind | split-window -h -c "#{pane_current_path}"
      bind - split-window -v -c "#{pane_current_path}"
      # <prefix>a:下方开 30% 的 code agent 窗格;想开窗即进 agent,结尾加 "claude" 或 "codex"
      bind a split-window -v -l 30% -c "#{pane_current_path}"
      bind -T copy-mode-vi v send -X begin-selection
      bind -T copy-mode-vi y send -X copy-selection-and-cancel
      bind r source-file ~/.config/tmux/tmux.conf \; display "tmux reloaded"
    '';
  };
}
