{ ... }:
{
  imports = [
    ./packages.nix
    ./shell.nix
    ./programs.nix
    ./neovim.nix # LazyVim(pure-Nix)+ LSP/DAP/formatters(见 home/neovim.nix)
    ./ideavim.nix # IdeaVim 声明式 .ideavimrc(重型 Java 用 IntelliJ;见 home/ideavim.nix)
    ./ghostty.nix # Ghostty 终端声明式配置(macOS)
    # services.nix 已移到 modules/agent-harness/,在 lib/default.nix 的模块列表里注册
  ];
  # username / homeDirectory 由 flake.nix 注入,这里不写死
  home.stateVersion = "25.05"; # 首次安装的版本,定下后别再改
  programs.home-manager.enable = true; # 提供并自管理 home-manager 命令
}
