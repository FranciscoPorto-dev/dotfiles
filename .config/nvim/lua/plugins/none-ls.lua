return {
  {
    "nvimtools/none-ls.nvim",
    dependencies = {
      "nvimtools/none-ls-extras.nvim",
    },
    config = function()
      local null_ls = require("null-ls") -- ✅ CORRECT MODULE NAME

      local f, d = null_ls.builtins.formatting, null_ls.builtins.diagnostics

      -- only use tools that are installed on this machine
      local function if_installed(source, cmd)
        return source.with({
          condition = function()
            return vim.fn.executable(cmd) == 1
          end,
        })
      end

      null_ls.setup({
        sources = {
          if_installed(f.stylua, "stylua"),
          if_installed(f.prettier, "prettier"),
          if_installed(d.erb_lint, "erblint"),
          if_installed(d.rubocop, "rubocop"),
          if_installed(f.rubocop, "rubocop"),
          if_installed(f.clang_format, "clang-format"),
        },
      })

      vim.keymap.set("n", "<leader>gf", function()
        vim.lsp.buf.format({ async = true })
      end, { desc = "Format with LSP" })
    end,
  },

  {
    -- "main" is the rewrite for current Neovim; it needs the tree-sitter CLI
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    dependencies = { "williamboman/mason.nvim" }, -- puts mason's tools on PATH
    config = function()
      local ts = require("nvim-treesitter")
      local can_install = vim.fn.executable("tree-sitter") == 1

      if can_install then
        ts.install({
          "bash",
          "html",
          "javascript",
          "json",
          "lua",
          "markdown",
          "markdown_inline",
          "python",
          "query",
          "regex",
          "tsx",
          "typescript",
          "vim",
          "yaml",
          "slint",
          "cpp",
        })
      end

      local function start(buf, lang)
        if vim.api.nvim_buf_is_valid(buf) and pcall(vim.treesitter.start, buf, lang) then
          if vim.treesitter.query.get(lang, "indents") then
            vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
          return true
        end
      end

      vim.api.nvim_create_autocmd("FileType", {
        callback = function(ev)
          local lang = vim.treesitter.language.get_lang(ev.match)
          if not lang or start(ev.buf, lang) then
            return
          end
          -- install missing parsers the first time a filetype is opened
          if can_install and vim.list_contains(ts.get_available(), lang) then
            ts.install({ lang }):await(vim.schedule_wrap(function(err)
              if not err then
                start(ev.buf, lang)
              end
            end))
          end
        end,
      })
    end,
  },
  {
    "windwp/nvim-ts-autotag",
    event = "InsertEnter",
    config = function()
      require("nvim-ts-autotag").setup({
        opts = {
          enable_close = true,
          enable_rename = true,
          enable_close_on_slash = true,
        },
      })
    end,
  },
}
