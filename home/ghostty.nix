{ lib, pkgs, ... }:
# Ghostty 终端(macOS)。app 由 Homebrew cask 安装(见 modules/homebrew/Brewfile),
# 这里只声明式管理 ~/.config/ghostty/config。参考 azusachino/harus-nix。
# Linux 上为 no-op(mkIf isDarwin)。
{
  xdg.configFile = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    "ghostty/config".text = ''
      theme = "catppuccin mocha"

      font-family = "MesloLGM Nerd Font"
      font-size = 14
      font-thicken = true

      background-opacity = 0.95
      window-decoration = true
      window-padding-x = 8
      window-padding-y = 8
      window-padding-balance = true
      macos-titlebar-style = tabs

      # 新 tab/split/window 继承当前工作目录
      window-inherit-working-directory = true
      tab-inherit-working-directory = true
      split-inherit-working-directory = true
      quit-after-last-window-closed = true

      cursor-style = bar
      cursor-style-blink = false

      # shell 集成(prompt 感知、click-to-move)
      shell-integration = detect
      shell-integration-features = no-cursor

      # 剪贴板:允许 OSC 52 读取(Claude Code 等),选中即复制
      clipboard-read = allow
      copy-on-select = clipboard
      clipboard-trim-trailing-spaces = true
      mouse-hide-while-typing = true

      scrollback-limit = 16777216
      split-preserve-zoom = navigation

      keybind = cmd+c=copy_to_clipboard
      keybind = cmd+v=paste_from_clipboard
      keybind = cmd+t=new_tab
      keybind = cmd+n=new_window
      keybind = cmd+w=close_surface
      keybind = cmd+left=previous_tab
      keybind = cmd+right=next_tab
      keybind = cmd+d=new_split:right
      keybind = cmd+shift+d=new_split:down
      keybind = cmd+e=equalize_splits
      keybind = cmd+z=toggle_split_zoom
    '';
  };
}
