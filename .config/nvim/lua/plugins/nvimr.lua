return {
  "R-nvim/R.nvim",
  -- Only required if you also set defaults.lazy = true
  lazy = false,
  cond = vim.fn.executable("R") == 1,
}
