{ ... }:
{
  # IdeaVim:声明式管理 ~/.ideavimrc(IntelliJ 里的 vim 模拟;键位刻意对齐 LazyVim,肌肉记忆可迁移)。
  # 注意:IdeaVim 插件本身要在 IDEA 的 Settings → Plugins → Marketplace 里装并启用,
  #       无法用 Nix/brew 管理;装好后这份 ~/.ideavimrc 才会生效。IDEA 本体见 modules/homebrew/Brewfile。
  # 说明:已把你原来手写的 ~/.ideavimrc(surround/easymotion/commentary/matchit/highlightedyank)合并进来;
  #       首次切换用 `home-manager switch -b backup`,原文件会备份为 ~/.ideavimrc.backup。
  home.file.".ideavimrc".text = ''
    let mapleader = " "
    set clipboard+=unnamed,ideaput
    set number relativenumber scrolloff=8
    set incsearch hlsearch ignorecase smartcase

    " 模拟插件(保留你原有的 + 常用;各需在 IDE 里装对应 IdeaVim 插件)
    set surround
    set easymotion        " 需 IDE 装 IdeaVim-EasyMotion + AceJump
    set commentary
    set matchit
    set highlightedyank
    set ideajoin
    set ideamarks

    sethandler <C-o> a:ide
    sethandler <C-i> a:ide

    " LSP 式导航 → IntelliJ action(对齐 LazyVim 键位)
    nnoremap gd :action GotoDeclaration<CR>
    nnoremap gi :action GotoImplementation<CR>
    nnoremap gr :action FindUsages<CR>
    nnoremap K  :action QuickJavaDoc<CR>
    nnoremap <leader>rn :action RenameElement<CR>
    nnoremap <leader>ca :action ShowIntentionActions<CR>
    nnoremap <leader>cf :action ReformatCode<CR>
    nnoremap ]d :action GotoNextError<CR>
    nnoremap [d :action GotoPreviousError<CR>
    nnoremap <leader>ff :action GotoFile<CR>
    nnoremap <leader>fg :action FindInPath<CR>
    nnoremap <leader>fb :action RecentFiles<CR>
    nnoremap <leader>db :action ToggleLineBreakpoint<CR>
    nnoremap <leader>dc :action Debug<CR>
  '';
}
