return {
  {
    "williamboman/mason.nvim",
    lazy = false,
    config = function()
      require("mason").setup()
    end,
  },
  {
    "williamboman/mason-lspconfig.nvim",
    lazy = false,
    dependencies = { "williamboman/mason.nvim", "neovim/nvim-lspconfig" },
    opts = {
      -- stylua already runs through none-ls
      automatic_enable = { exclude = { "stylua" } },
      ensure_installed = {
        "clangd",
        "neocmake",
        "cssls",
        "emmet_ls",
        "eslint",
        "harper_ls",
        "html",
        "intelephense",
        "lua_ls",
        "pylsp",
        "rust_analyzer",
        "slint_lsp",
        "tailwindcss",
        "ts_ls",
      },
    },
  },
  {
    "neovim/nvim-lspconfig",
    lazy = false,
    dependencies = { "hrsh7th/cmp-nvim-lsp" },
    config = function()
      -- mason-lspconfig enables every server it installs, so only shared settings go here
      vim.lsp.config("*", {
        capabilities = require("cmp_nvim_lsp").default_capabilities(),
      })

      -- not managed by mason
      if vim.fn.executable("solargraph") == 1 then
        vim.lsp.enable("solargraph")
      end

      vim.keymap.set("n", "K", vim.lsp.buf.hover, {})
      vim.keymap.set("n", "<leader>gd", vim.lsp.buf.definition, {})
      vim.keymap.set("n", "<leader>gr", vim.lsp.buf.references, {})
      vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, {})
    end,
  },
}
