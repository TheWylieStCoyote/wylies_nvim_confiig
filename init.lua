-- Neovim started from a directory that has since been deleted (e.g. a removed
-- git worktree) has no working directory at all. Root detection then asserts
-- inside vim.fs, which breaks nvim-lspconfig's setup, copilot and lazygit.
-- Move to the nearest directory that still exists before anything loads.
do
  local uv = vim.uv or vim.loop
  if not uv.cwd() then
    local gone = vim.env.PWD
    local dir = gone
    while dir and not uv.fs_stat(dir) do
      local parent = vim.fs.dirname(dir)
      dir = parent ~= dir and parent or nil
    end
    dir = dir or vim.env.HOME or "/"
    vim.api.nvim_set_current_dir(dir)
    vim.api.nvim_create_autocmd("User", {
      pattern = "VeryLazy",
      once = true,
      callback = function()
        vim.notify(
          ("Working directory %s no longer exists.\nUsing %s instead."):format(gone or "(unknown)", dir),
          vim.log.levels.WARN,
          { title = "init.lua" }
        )
      end,
    })
  end
end

-- Enable bytecode caching for faster startup (Neovim 0.9+)
if vim.loader then
  vim.loader.enable()
end

-- bootstrap lazy.nvim, LazyVim and your plugins
require("config.lazy")
