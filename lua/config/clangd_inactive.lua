-- Dim code inside inactive preprocessor branches while keeping its syntax colours.
--
-- clangd marks inactive branches (#if 0, an #ifdef that is not defined, ...) with
-- a "comment" semantic token, which Neovim would draw as one flat comment colour
-- on top of treesitter. We blank that highlight and instead, for every visible
-- inactive line, re-apply each treesitter capture with a faded copy of its
-- highlight group. Neovim has no per-region opacity, so the fading is done by
-- blending each group's foreground towards the background colour.

local M = {}

local FADE = 0.5 -- 0 = unchanged, 1 = invisible
local PRIORITY = 126 -- just above LSP semantic tokens (125)

local filetypes = { c = true, cpp = true, objc = true, objcpp = true, cuda = true }
local skip_captures = { spell = true, nospell = true, conceal = true, none = true }

local ns = vim.api.nvim_create_namespace("clangd_inactive_dim")
local dim_groups = {} -- source group name -> faded group name, or false
local theme_bg -- last background the colorscheme gave Normal (before transparency)

local function blend(fg, bg, t)
  local function channel(shift)
    local f = bit.band(bit.rshift(fg, shift), 0xff)
    local b = bit.band(bit.rshift(bg, shift), 0xff)
    return bit.lshift(math.floor(f + (b - f) * t + 0.5), shift)
  end
  return channel(16) + channel(8) + channel(0)
end

local function background()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  return normal.bg or theme_bg or (vim.o.background == "light" and 0xffffff or 0x000000)
end

-- Effective definition of a group, walking "@a.b.c" -> "@a.b" -> "@a" like
-- Neovim does for undefined capture groups.
local function resolve(name)
  while name do
    local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
    if next(hl) then
      return hl
    end
    name = name:match("^(.*)%.[^.]+$")
  end
end

local function dim_group(name)
  local cached = dim_groups[name]
  if cached ~= nil then
    return cached
  end
  local hl = resolve(name)
  local group = false
  if hl then
    group = "ClangdInactive" .. name:gsub("[^%w]", "_")
    hl.bg, hl.ctermbg, hl.ctermfg, hl.blend = nil, nil, nil, nil
    if hl.fg then
      hl.fg = blend(hl.fg, background(), FADE)
    end
    vim.api.nvim_set_hl(0, group, hl)
  end
  dim_groups[name] = group
  return group
end

local function is_inactive(buf, row, col)
  local tokens = vim.lsp.semantic_tokens.get_at_pos(buf, row, col)
  for _, token in ipairs(tokens or {}) do
    if token.type == "comment" then
      return true
    end
  end
  return false
end

local function mark(buf, row, start_col, end_col, group)
  vim.api.nvim_buf_set_extmark(buf, ns, row, start_col, {
    end_col = end_col,
    hl_group = group,
    priority = PRIORITY,
    ephemeral = true,
  })
end

local function on_line(_, _, buf, row)
  local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
  local indent = line and line:find("%S")
  if not indent or not is_inactive(buf, row, indent - 1) then
    return
  end

  -- Text with no capture is drawn with Normal: fade that first.
  local base = dim_group("Normal")
  if base then
    mark(buf, row, 0, #line, base)
  end

  local parser = vim.treesitter.get_parser(buf, nil, { error = false })
  local tree = parser and parser:trees()[1]
  local query = parser and vim.treesitter.query.get(parser:lang(), "highlights")
  if not tree or not query then
    return
  end
  local lang = parser:lang()
  for id, node in query:iter_captures(tree:root(), buf, row, row + 1) do
    local capture = query.captures[id]
    if not skip_captures[capture] and capture:sub(1, 1) ~= "_" then
      local group = dim_group("@" .. capture .. "." .. lang)
      local srow, scol, erow, ecol = node:range()
      if srow < row then
        scol = 0
      end
      if erow > row then
        ecol = #line
      end
      if group and srow <= row and erow >= row and ecol > scol then
        mark(buf, row, scol, ecol, group)
      end
    end
  end
end

local function reset_highlights()
  dim_groups = {}
  theme_bg = vim.api.nvim_get_hl(0, { name = "Normal", link = false }).bg or theme_bg
  for ft in pairs(filetypes) do
    vim.api.nvim_set_hl(0, "@lsp.type.comment." .. ft, {})
  end
end

function M.setup()
  reset_highlights()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("clangd_inactive_regions", { clear = true }),
    callback = reset_highlights,
  })
  vim.api.nvim_set_decoration_provider(ns, {
    on_win = function(_, _, buf)
      return filetypes[vim.bo[buf].filetype] == true
    end,
    on_line = function(...)
      -- Never let a highlighting nicety break redraw.
      pcall(on_line, ...)
    end,
  })
end

return M
