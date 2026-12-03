{pkgs, ...}: let
  treesitterPlugin = pkgs.vimPlugins.nvim-treesitter;
  treesitterGrammars = [
    "bash"
    "css"
    "diff"
    "dockerfile"
    "fish"
    "gitcommit"
    "gitignore"
    "go"
    "gomod"
    "gosum"
    "gotmpl"
    "gowork"
    "html"
    "java"
    "javadoc"
    "javascript"
    "json"
    "lua"
    "luadoc"
    "markdown"
    "markdown_inline"
    "nix"
    "python"
    "query"
    "regex"
    "rust"
    "sql"
    "toml"
    "tsx"
    "typescript"
    "typst"
    "vim"
    "vimdoc"
    "yaml"
    "zig"
  ];
  treesitterGrammarPlugins =
    builtins.attrValues
    (pkgs.lib.getAttrs treesitterGrammars pkgs.vimPlugins.nvim-treesitter.grammarPlugins);
  treesitterGrammarSetLua = ''
    {
      ${pkgs.lib.concatMapStringsSep "\n      " (grammar: ''["${grammar}"] = true,'') treesitterGrammars}
    }
  '';
in {
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    withPython3 = false;
    withRuby = false;
    viAlias = true;
    vimAlias = true;
    vimdiffAlias = true;

    # lazy.nvim is Nix-pinned; Treesitter is wired through initLua below so
    # LazyVim configures the Nix-provided plugin and grammars.
    plugins = with pkgs.vimPlugins; [lazy-nvim];

    # LSP servers and formatters provided as system binaries
    extraPackages = with pkgs; [
      tree-sitter gcc ripgrep fd
      lua-language-server nixd bash-language-server
      gopls
      basedpyright
      vscode-langservers-extracted
      typescript-language-server
      yaml-language-server
      dockerfile-language-server
      taplo
      stylua nixfmt shfmt yamlfmt gotools prettierd
      ruff
      golangci-lint delve
      (python3.withPackages (ps: [ ps.debugpy ]))
    ];

    initLua = ''
      local function use_nix_treesitter()
        vim.opt.rtp:prepend("${treesitterPlugin}")
        vim.opt.rtp:prepend("${treesitterPlugin}/runtime")
        ${pkgs.lib.concatMapStringsSep "\n" (plugin: ''vim.opt.rtp:prepend("${plugin}")'') treesitterGrammarPlugins}
      end

      -- Bootstrap lazy.nvim from Nix store
      vim.opt.rtp:prepend("${pkgs.vimPlugins.lazy-nvim}")

      -- Provide nvim-treesitter and Nix-built grammars without runtime installs
      use_nix_treesitter()

      -- Bootstrap LazyVim
      require("config.lazy")

      -- lazy.nvim rebuilds runtimepath during setup, so restore parser/query paths.
      use_nix_treesitter()

      local nix_treesitter_grammars = ${treesitterGrammarSetLua}

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("nix_treesitter_highlights", { clear = true }),
        callback = function(ev)
          local lang = vim.treesitter.language.get_lang(ev.match) or ev.match
          if not nix_treesitter_grammars[lang] then
            return
          end

          local lang_ok = pcall(vim.treesitter.language.add, lang)
          if lang_ok and vim.treesitter.query.get(lang, "highlights") then
            pcall(vim.treesitter.start, ev.buf, lang)
          end
        end,
      })
    '';
  };

  # ── Lua config files ──────────────────────────────────────────────────────

  xdg.configFile."nvim/lua/config/lazy.lua".text = ''
    -- Prevent lazy.nvim from crashing when trying to generate helptags in the read-only Nix store
    local orig_nvim_cmd = vim.api.nvim_cmd
    vim.api.nvim_cmd = function(cmd, opts)
      if type(cmd) == "table" and cmd.cmd == "helptags" and cmd.args and type(cmd.args[1]) == "string" and cmd.args[1]:match("/nix/store") then
        return ""
      end
      return orig_nvim_cmd(cmd, opts)
    end

    -- Note: We already prepended the Nix store path for lazy.nvim in init.lua

    require("lazy").setup({
      spec = {
        -- add LazyVim and import its plugins
        { "LazyVim/LazyVim", import = "lazyvim.plugins" },

        -- import/override with your plugins
        { import = "plugins" },
      },
      defaults = {
        -- Use latest commits and pin resolved versions in the lazy lockfile.
        version = false,
      },
      install = {
        colorscheme = { "catppuccin" },
        missing = true,  -- install missing plugins on first launch / after nvim-clean
      },
      checker = { enabled = false }, -- update manually with :Lazy update
      readme = { enabled = false }, -- Prevent writing doc/tags to Nix store
      lockfile = vim.fn.stdpath("state") .. "/lazy-lock.json", -- Avoid read-only config dir
      performance = {
        rtp = {
          -- disable some rtp plugins
          disabled_plugins = {
            "gzip",
            "tarPlugin",
            "tohtml",
            "tutor",
            "zipPlugin",
          },
        },
      },
    })
  '';

  xdg.configFile."nvim/lua/config/options.lua".text = ''
    -- Options are automatically loaded before lazy.nvim startup
    -- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
    -- Add any additional options here

    local opt = vim.opt

    -- Overrides not present in LazyVim defaults or explicitly preferred
    opt.termguicolors  = true
    opt.wrap           = false
    opt.updatetime     = 200
  '';

  xdg.configFile."nvim/lua/config/keymaps.lua".text = ''
    -- Keymaps are automatically loaded on the VeryLazy event
    -- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
    -- Add any additional keymaps here

    local map = vim.keymap.set

    -- Stay in indent mode
    map("v", "<", "<gv")
    map("v", ">", ">gv")

    -- Quickfix
    map("n", "<leader>qo", ":copen<CR>",  { desc = "Open quickfix" })
    map("n", "<leader>qc", ":cclose<CR>", { desc = "Close quickfix" })
  '';

  xdg.configFile."nvim/lua/config/autocmds.lua".text = ''
    -- Autocmds are automatically loaded on the VeryLazy event
    -- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
    -- Add any additional autocmds here

    local augroup  = vim.api.nvim_create_augroup
    local autocmd  = vim.api.nvim_create_autocmd

    -- Trim trailing whitespace on save
    autocmd("BufWritePre", {
      group    = augroup("trim_whitespace", { clear = true }),
      pattern  = "*",
      callback = function() vim.cmd("%s/\\s\\+$//e") end,
    })

    -- Java:4 空格缩进;格式化交给 IntelliJ(nvim 端关自动格式化,4 空格不被回弹)
    autocmd("FileType", {
      group    = augroup("java_indent", { clear = true }),
      pattern  = "java",
      callback = function()
        vim.bo.shiftwidth  = 4
        vim.bo.tabstop     = 4
        vim.bo.softtabstop = 4
        vim.bo.expandtab   = true
        vim.b.autoformat   = false
      end,
    })

    -- Go:硬 Tab(gofmt 强制),只把 Tab 显示成 4 列宽(不是换成空格)
    autocmd("FileType", {
      group    = augroup("go_indent", { clear = true }),
      pattern  = "go",
      callback = function()
        vim.bo.expandtab   = false
        vim.bo.tabstop     = 4
        vim.bo.shiftwidth  = 4
        vim.bo.softtabstop = 0
      end,
    })
  '';

  # ── Plugins ───────────────────────────────────────────────────────────────

  xdg.configFile."nvim/lua/plugins/lsp.lua".text = ''
    return {
      { "mason-org/mason-lspconfig.nvim", enabled = false },
      {
        "neovim/nvim-lspconfig",
        opts = {
          inlay_hints = { enabled = true },
          codelens = { enabled = true },
          servers = {
            lua_ls = {},
            nixd = {},
            bashls = {},
            gopls = {
              settings = {
                gopls = {
                  hints = {
                    assignVariableTypes = true,
                    compositeLiteralFields = true,
                    compositeLiteralTypes = true,
                    constantValues = true,
                    functionTypeParameters = true,
                    parameterNames = true,
                    rangeVariableTypes = true,
                  },
                  codelenses = {
                    test = true,
                    tidy = true,
                    generate = true,
                    run_govulncheck = true,
                    upgrade_dependency = true,
                  },
                  analyses = {
                    unusedparams = true,
                    nilness = true,
                    unusedwrite = true,
                    useany = true,
                  },
                  staticcheck = true,
                  usePlaceholders = true,
                  gofumpt = false,
                },
              },
            },
            basedpyright = {},
            jsonls = {},
            html = {},
            cssls = {},
            eslint = {},
            ts_ls = {},
            yamlls = {},
            dockerls = {},
            taplo = {},
          },
          setup = {
            ["*"] = function(server, opts)
              require("lspconfig")[server].setup(opts)
              return true
            end,
          },
        },
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/colorscheme.lua".text = ''
    return {
      {
        "catppuccin/nvim",
        name = "catppuccin",
        lazy = false,
        priority = 1000,
        opts = {
          flavour = "mocha",
          integrations = {
            telescope  = true,
            gitsigns   = true,
            treesitter = true,
            which_key  = true,
            mini       = { enabled = true },
            lualine    = true,
            noice      = true,
          },
          custom_highlights = function(colors)
            return {
              ["@comment"] = { fg = colors.overlay0, style = { "italic" } },
              ["@constant"] = { fg = colors.peach },
              ["@constructor"] = { fg = colors.yellow },
              ["@function"] = { fg = colors.blue },
              ["@function.method"] = { fg = colors.sky },
              ["@keyword"] = { fg = colors.mauve, style = { "italic" } },
              ["@module"] = { fg = colors.lavender },
              ["@property"] = { fg = colors.teal },
              ["@string"] = { fg = colors.green },
              ["@type"] = { fg = colors.yellow },
              ["@variable"] = { fg = colors.text },
              ["@variable.member"] = { fg = colors.teal },

              ["@function.go"] = { fg = colors.blue },
              ["@function.method.go"] = { fg = colors.sky },
              ["@property.go"] = { fg = colors.teal },
              ["@type.go"] = { fg = colors.yellow },

              ["@function.rust"] = { fg = colors.sky },
              ["@lifetime.rust"] = { fg = colors.peach, style = { "italic" } },
              ["@type.rust"] = { fg = colors.yellow },

              ["@constructor.typescript"] = { fg = colors.yellow },
              ["@function.typescript"] = { fg = colors.blue },
              ["@property.typescript"] = { fg = colors.teal },
            }
          end,
        },
      },
      {
        "LazyVim/LazyVim",
        opts = {
          colorscheme = "catppuccin",
        },
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/formatting.lua".text = ''
    return {
      {
        "stevearc/conform.nvim",
        opts = {
          formatters_by_ft = {
            lua        = { "stylua" },
            nix        = { "nixfmt" },
            sh         = { "shfmt" },
            go         = { "goimports", "gofmt" },
            python     = { "ruff_format" },
            javascript = { "prettierd" },
            typescript = { "prettierd" },
            json       = { "prettierd" },
            yaml       = { "prettierd" },
            markdown   = { "prettierd" },
            toml       = { "taplo" },
          },
        },
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/treesitter.lua".text = ''
    return {
      {
        "nvim-treesitter/nvim-treesitter",
        dir = "${treesitterPlugin}",
        build = false,
        opts = function(_, opts)
          opts.ensure_installed = {}
          opts.auto_install = false
          opts.highlight = vim.tbl_deep_extend("force", opts.highlight or {}, {
            enable = true,
            additional_vim_regex_highlighting = false,
          })
          return opts
        end,
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/dap.lua".text = ''
    return {
      {
        "mfussenegger/nvim-dap",
        dependencies = {
          "rcarriga/nvim-dap-ui",
          "nvim-neotest/nvim-nio",
          "leoluz/nvim-dap-go",
          "mfussenegger/nvim-dap-python",
        },
        keys = {
          { "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "Toggle Breakpoint" },
          { "<leader>dc", function() require("dap").continue() end, desc = "Continue" },
          { "<leader>do", function() require("dap").step_over() end, desc = "Step Over" },
          { "<leader>di", function() require("dap").step_into() end, desc = "Step Into" },
          { "<leader>du", function() require("dapui").toggle() end, desc = "Toggle DAP UI" },
        },
        config = function()
          local dap = require("dap")
          local dapui = require("dapui")
          dapui.setup()
          require("dap-go").setup()
          -- Pin debugpy to the Nix python that actually bundles it (the global
          -- python3 on PATH has no debugpy, so a bare "python3" would fail).
          local ok_py, dap_python = pcall(require, "dap-python")
          if ok_py then dap_python.setup("${pkgs.python3.withPackages (ps: [ ps.debugpy ])}/bin/python3") end
          dap.listeners.after.event_initialized["dapui_config"] = function() dapui.open() end
          dap.listeners.before.event_terminated["dapui_config"] = function() dapui.close() end
          dap.listeners.before.event_exited["dapui_config"] = function() dapui.close() end
        end,
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/trouble.lua".text = ''
    return {
      {
        "folke/trouble.nvim",
        cmd = { "Trouble" },
        keys = {
          { "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", desc = "Diagnostics (Trouble)" },
          { "<leader>xX", "<cmd>Trouble diagnostics toggle filter.buf=0<cr>", desc = "Buffer Diagnostics (Trouble)" },
        },
        opts = {},
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/blink.lua".text = ''
    return {
      {
        "saghen/blink.cmp",
        opts = {
          keymap = {
            -- <Esc> closes the completion menu but stays in insert mode;
            -- press it again to leave insert as usual. (Auto-popup stays on.)
            ["<Esc>"] = { "hide", "fallback" },
          },
        },
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/java.lua".text = ''
    -- nvim-java:开箱即用的 Java IDE 层,取代手写 nvim-jdtls。
    return {
      -- nvim-java 需要把它的 registry 加进 mason(仅用于 Java jar 的安装)。
      {
        "mason-org/mason.nvim",
        opts = {
          registries = {
            "github:nvim-java/mason-registry",
            "github:mason-org/mason-registry",
          },
        },
      },
      {
        "nvim-java/nvim-java",
        ft = { "java" }, -- 只在打开 .java 时加载(主力是 Go,省启动开销)
        dependencies = {
          "JavaHello/spring-boot.nvim",
          "MunifTanjim/nui.nvim",
          "mfussenegger/nvim-dap",
          "neovim/nvim-lspconfig",
        },
        config = function()
          require("java").setup({
            -- 用 Nix 的 JDK21 跑 jdtls,不下载 JDK25。
            jdk = { auto_install = false, path = "${pkgs.jdk21.home}" },
          })
          vim.lsp.enable("jdtls")
        end,
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/lint.lua".text = ''
    return {
      {
        "mfussenegger/nvim-lint",
        opts = { linters_by_ft = { go = { "golangcilint" } } },
      },
    }
  '';

  xdg.configFile."nvim/lua/plugins/tmux-navigator.lua".text = ''
    return {
      {
        "christoomey/vim-tmux-navigator",
        cmd = { "TmuxNavigateLeft", "TmuxNavigateDown", "TmuxNavigateUp", "TmuxNavigateRight", "TmuxNavigatePrevious" },
        keys = {
          { "<C-h>", "<cmd><C-U>TmuxNavigateLeft<cr>" },
          { "<C-j>", "<cmd><C-U>TmuxNavigateDown<cr>" },
          { "<C-k>", "<cmd><C-U>TmuxNavigateUp<cr>" },
          { "<C-l>", "<cmd><C-U>TmuxNavigateRight<cr>" },
        },
      },
    }
  '';

  # ── markdown:编辑器内渲染(render-markdown)+ 浏览器实时预览(mkdp,Nix 预构建免 yarn) ──
  xdg.configFile."nvim/lua/plugins/markdown.lua".text = ''
    return {
      -- 编辑器内渲染:纯 Lua,复用 Nix 的 treesitter markdown 语法,无构建、无浏览器。
      -- 打开 .md 自动渲染标题/表格/代码块/清单/checkbox/callout;光标所在行还原成源码。
      {
        "MeanderingProgrammer/render-markdown.nvim",
        ft = { "markdown" },
        dependencies = { "nvim-treesitter/nvim-treesitter" },
        opts = {},
        keys = {
          { "<leader>um", "<cmd>RenderMarkdown toggle<cr>", desc = "Toggle Markdown render" },
        },
      },
      -- 浏览器实时预览::MarkdownPreview 开浏览器、边写边刷、滚动同步。
      -- 用 Nix 预构建版(app/ 已构建好),lazy 只负责懒加载,不跑 build。
      {
        "iamcco/markdown-preview.nvim",
        dir = "${pkgs.vimPlugins.markdown-preview-nvim}",
        build = false,
        ft = { "markdown" },
        cmd = { "MarkdownPreview", "MarkdownPreviewStop", "MarkdownPreviewToggle" },
        keys = {
          { "<leader>mp", "<cmd>MarkdownPreviewToggle<cr>", desc = "Markdown Preview (browser)" },
        },
        config = function()
          vim.g.mkdp_auto_close = 0
          vim.g.mkdp_theme = "dark"
        end,
      },
    }
  '';
}
