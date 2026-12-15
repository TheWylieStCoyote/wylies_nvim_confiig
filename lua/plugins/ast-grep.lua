-- ast-grep Configuration
-- Structural (tree-sitter based) search and replace through grug-far.nvim

return {
  -- Mason: install the ast-grep CLI (mason's bin dir is on Neovim's PATH)
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      vim.list_extend(opts.ensure_installed or {}, {
        "ast-grep",
      })
    end,
  },

  -- grug-far: open directly in the ast-grep engine.
  -- `<leader>sr` (LazyVim) still opens the ripgrep engine; inside either
  -- window `<localleader>e` swaps engines.
  {
    "MagicDuck/grug-far.nvim",
    keys = {
      {
        "<leader>sA",
        function()
          local ext = vim.bo.buftype == "" and vim.fn.expand("%:e")
          require("grug-far").open({
            engine = "astgrep",
            transient = true,
            prefills = {
              filesFilter = ext and ext ~= "" and "*." .. ext or nil,
            },
          })
        end,
        mode = { "n", "x" },
        desc = "Search and Replace (ast-grep)",
      },
    },
  },
}
