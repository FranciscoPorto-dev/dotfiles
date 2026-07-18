return {
  { "catppuccin/nvim",        priority = 1000, lazy = false },
  {
    "rose-pine/neovim",
    priority = 1000,
    lazy = false,
    config = function()
      require("rose-pine").setup({
        variant = "main",
      })
    end,
  },
  { "folke/tokyonight.nvim",  lazy = false,    priority = 1000 },
  { "EdenEast/nightfox.nvim", lazy = false,    priority = 1000 },
  {
    "AlexvZyl/nordic.nvim",
    lazy = false,
    priority = 1000,
  },
  {
    "arzg/vim-colors-xcode",
    lazy = false,
    priority = 1000,
  },
  {
    "ribru17/bamboo.nvim",
    lazy = false,
    priority = 1000,
  },
  {
    "vague2k/vague.nvim",
    config = function()
      require("vague").setup({
        -- optional configuration here
      })
    end,
  },
  {
    "craftzdog/solarized-osaka.nvim",
    lazy = false,
    priority = 1000,
    opts = {},
  },
  {
    "sontungexpt/witch",
    priority = 1000,
    lazy = false,
  },
  {
    "comfysage/evergarden",
    priority = 1000, -- Colorscheme plugin is loaded first before any other plugins
    opts = {
      transparent_background = true,
      contrast_dark = "medium", -- 'hard'|'medium'|'soft'
      overrides = {},        -- add custom overrides
    },
  },
  {
    "savq/melange-nvim",
    priority = 1000,
    lazy = false,
  },
  {
    "sainnhe/sonokai",
    lazy = false,
    priority = 1000,
    config = function()
      -- Optionally configure and load the colorscheme
      -- directly inside the plugin declaration.
      vim.g.sonokai_enable_italic = true
    end,
  },
  { "ellisonleao/gruvbox.nvim", priority = 1000, config = true, opts = {} },
  {
    "sainnhe/gruvbox-material",
    lazy = false,
    priority = 1000,
    config = function()
      -- Optionally configure and load the colorscheme
      -- directly inside the plugin declaration.
      vim.g.gruvbox_material_enable_italic = true
    end,
  },
  {
    "shaunsingh/nord.nvim",
  },
  {
    "olivercederborg/poimandres.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      require("poimandres").setup({
        -- leave this setup function empty for default config
        -- or refer to the configuration section
        -- for configuration options
      })
    end,

    -- optionally set the colorscheme within lazy config
    init = function()
      vim.cmd("colorscheme poimandres")
    end,
  },
  {
    "sho-87/kanagawa-paper.nvim",
    lazy = false,
    priority = 1000,
    opts = {},
    config = function()
      require("kanagawa-paper").setup({
        commentStyle = { italic = true },
        functionStyle = { italic = false },
        keywordStyle = { italic = false, bold = false },
        statementStyle = { italic = false, bold = false },
        typeStyle = { italic = false },
      })
    end,
  },
  {
    "Yazeed1s/minimal.nvim",
    lazy = false,
    priority = 1000,
  },
  {
    "mellow-theme/mellow.nvim",
    lazy = false,
    priority = 1000,
  },
  {
    "rjshkhr/shadow.nvim",
    priority = 1000,
    config = function()
      vim.opt.termguicolors = true
      vim.cmd.colorscheme("shadow")
    end,
  },
  {
    "kdheepak/monochrome.nvim",
    priority = 1000,
    lazy = false,
  },
  -- Using lazy.nvim
  {
    "metalelf0/black-metal-theme-neovim",
    lazy = false,
    priority = 1000,
    config = function()
      require("black-metal").setup({
        -- optional configuration here
      })
      require("black-metal").load()
    end,
  },
}
