local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable", -- latest stable release
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

if vim.g.neovide then
  vim.cmd("let g:neovide_transparency=0.8")
  vim.cmd("let g:neovide_window_blurred = v:true")
  vim.cmd("let g:neovide_padding_top = 20")
  vim.cmd("let g:neovide_padding_bottom = 10")
  vim.cmd("let g:neovide_padding_right = 5")
  vim.cmd("let g:neovide_padding_left = 10")
  vim.cmd("let g:neovide_show_border = v:true")
end

require("vim-options")
require("lazy").setup("plugins")




