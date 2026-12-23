return {
  "uZer/pywal16.nvim",
  lazy = false,
  priority = 1000,
  config = function()
    -- the plugin doesn't set g:colors_name, so track whether it's the active scheme
    local active = false

    -- the plugin only sets its own groups, so wipe whatever the previous scheme left behind
    vim.api.nvim_create_autocmd("ColorSchemePre", {
      pattern = "pywal16",
      callback = function()
        vim.cmd("highlight clear")
      end,
    })

    vim.api.nvim_create_autocmd("ColorScheme", {
      callback = function(ev)
        active = ev.match == "pywal16"
        if active then
          vim.g.colors_name = "pywal16"
        end
      end,
    })

    -- re-apply when `wal` regenerates its cache, so open sessions follow the wallpaper
    local dir = vim.fn.expand("~/.cache/wal")
    local watcher = vim.uv.new_fs_event()
    local timer = vim.uv.new_timer()
    watcher:start(dir, {}, function(_, filename)
      if filename ~= "colors-wal.vim" then
        return
      end
      timer:start(200, 0, vim.schedule_wrap(function()
        if active then
          vim.cmd.colorscheme("pywal16")
        end
      end))
    end)
  end,
}
