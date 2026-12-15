# NeoComposer - Macro Manager

> Macro management with browse, edit, and replay

## Quick Reference

| Component | Tool |
|-----------|------|
| Plugin | ecthelionvi/NeoComposer.nvim |
| Persistence | sqlite |
| Integration | Telescope |

## Keybindings

| Key | Action |
|-----|--------|
| `q` | Toggle macro recording |
| `Q` | Play macro |
| `yq` | Yank macro |
| `cq` | Stop macro |
| `<C-n>` | Cycle to next macro |
| `<C-p>` | Cycle to previous macro |
| `<M-q>` | Toggle macro menu |

## Features

- Record, play, and manage macros
- Browse macro history in a floating menu
- Edit recorded macros as text
- Cycle through macro queue
- SQLite-backed persistence across sessions
- Yank macros to clipboard
- Telescope picker for macro selection

## Macro Menu

Press `<M-q>` (Alt-q) to open the floating menu:

```
+--------------------------------------------+
| Macro 1: iHello World<Esc>                 |
| Macro 2: dd3jp                             |
| Macro 3: ciw"<C-r>""<Esc>                  |
+--------------------------------------------+
```

- Menu window: 60 wide, 10 tall, rounded border

## Usage

```
1. q           -- Start recording a macro
2. (perform actions)
3. q           -- Stop recording
4. Q           -- Replay the macro
5. <C-n>/<C-p> -- Cycle between saved macros
6. <M-q>       -- Browse all macros
```

## Native Macros While NeoComposer Is Active

NeoComposer takes over `q` and `Q`, so `q{register}` no longer records into a
named register. It does not touch `@`, so `@{register}` still replays whatever
is in a register. That makes it possible to keep a few fixed macros in the
config and use NeoComposer for everything recorded on the fly.

## Pre-configured Macros

NeoComposer has no option for defining macros in the config: its list lives in
a SQLite database and only holds what has been recorded. For macros that should
always be available, and travel with this repo, use one of the two approaches
below.

### Preloaded registers

A macro is only keystrokes stored in a register. Fill the registers from the
config and replay them with `@{register}`:

```lua
-- lua/config/keymaps.lua
local function macro(reg, keys)
  vim.fn.setreg(reg, vim.keycode(keys))
end

macro("s", "A;<Esc>j")                -- append a semicolon, move down a line
macro("w", 'ciw"<C-r>-"<Esc>')        -- wrap the word under the cursor in quotes
macro("l", "yiwoprint(<C-r>0)<Esc>")  -- add a print of the word under the cursor
```

| Keys | Result |
|------|--------|
| `@s` | Run the macro in register `s` |
| `5@s` | Run it five times (here: semicolons on five lines) |
| `@@` | Repeat the last macro that was run |
| `:5,10normal @s` | Run it on lines 5 to 10 |
| `:reg s w l` | Show what the registers contain |

Notes:

- `vim.keycode` converts `<Esc>`, `<C-r>`, `<CR>` and similar into real key
  codes, so the macro can be written readably.
- Put the calls in `lua/config/keymaps.lua` (LazyVim loads it after startup) or
  in a `VimEnter` autocmd. Neovim restores saved registers from its shada file
  after `init.lua` runs, which can overwrite registers set too early.
- Yanking or deleting into the same register replaces the macro for the rest of
  the session. It is restored on the next start.
- Pick letters that are not used as everyday yank registers.

### Keymaps

For a one-key shortcut that shows up in which-key, map the same keystrokes:

```lua
vim.keymap.set("n", "<leader>m;", "A;<Esc>j", { desc = "Append semicolon" })
```

A count is passed to the first command of the mapping rather than repeating the
whole thing, so `5<leader>m;` adds five semicolons to one line. Use a register
macro when the whole sequence should repeat.

### Which to use

| Goal | Use |
|------|-----|
| A few fixed macros in the config that repeat with a count | Preloaded registers |
| One-key shortcuts with descriptions | Keymaps |
| Keep whatever was recorded on the fly | NeoComposer (`q`, `Q`, `<M-q>`) |

## Configuration

Located in `lua/plugins/neocomposer.lua`

- Notifications enabled
- Delay timer: 150ms
- Most recent macro not auto-queued
