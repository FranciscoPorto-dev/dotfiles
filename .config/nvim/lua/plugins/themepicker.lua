return {
  "zaldih/themery.nvim",
  lazy = false,
  config = function()
    require("themery").setup({
      themes = {
        "kanagawa-dragon",
        "kanagawa-lotus",
        "catppuccin-mocha",
        "tokyonight-storm",
        "tokyonight-moon",
        "rose-pine-moon",
        "rose-pine-dawn",
        "rose-pine",
        "nightfox",
        "nordfox",
        "duskfox",
        "bamboo",
        "nordic",
        "vague",
        "solarized-osaka",
        "evergarden",
        "sonokai",
        "melange",
        "gruvbox",
        "gruvbox-material",
        "nord",
        "poimandres",
        "kanagawa-paper",
        "minimal",
        "mellow",
        "xcode",
        "shadow",
        "monochrome",
        "marduk",
        "pywal16"
      },
      livePreview = true,
    })
    vim.keymap.set("n", "<leader>th", ":Themery<CR>", { noremap = true, silent = true, desc = "Theme Switcher" })
  end,
}
