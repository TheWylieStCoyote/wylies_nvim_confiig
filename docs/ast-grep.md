# ast-grep - Structural Search & Replace

> Search and rewrite code by syntax (tree-sitter) instead of text, through grug-far

## Quick Reference

| Component | Tool |
|-----------|------|
| CLI | ast-grep (installed by Mason) |
| UI | MagicDuck/grug-far.nvim (LazyVim built-in) |
| Engine | tree-sitter patterns |

## Keybindings

### Opening

| Key | Mode | Action |
|-----|------|--------|
| `<leader>sA` | n, x | Search and replace with ast-grep (scoped to current file type) |
| `<leader>sr` | n, x | Search and replace with ripgrep (plain text / regex) |

### Inside the grug-far window

`<localleader>` is `\` (LazyVim default).

| Key | Action |
|-----|--------|
| `<Tab>` / `<S-Tab>` | Next / previous input line |
| `<Enter>` | Go to the result under the cursor |
| `<Down>` / `<Up>` | Open next / previous result |
| `\r` | Replace all matches |
| `\j` / `\k` | Apply next / previous replacement, one at a time |
| `\q` | Send results to the quickfix list |
| `\e` | Swap engine (ripgrep / ast-grep / ast-grep rules) |
| `\f` | Refresh results |
| `\b` | Abort a running search |
| `\c` | Close |
| `g?` | Show all keys |

## Usage

```
1. <leader>sA     -- Open from a file of the language you want to search
2. (type pattern) -- Fill in the Search line; results update live
3. <Tab>          -- Move to the Replace line (optional)
4. (type rewrite) -- Results become a preview of each change
5. <Esc>          -- Back to normal mode
6. \r             -- Apply everything, or \j to apply one match at a time
```

- The Files Filter line is pre-filled with the current file's extension (e.g. `*.lua`).
  Edit it to widen or narrow the search, or clear it to search every file.
- The search runs from Neovim's current working directory.
- Replacements are written straight to disk. Start from a clean git state so the
  result can be reviewed with `git diff` and reverted if needed.

## Writing Patterns

A pattern is ordinary code in the target language, with placeholders for the
parts that vary.

| Placeholder | Matches |
|-------------|---------|
| `$A` | Exactly one syntax node (expression, identifier, ...) |
| `$$$ARGS` | Zero or more nodes, e.g. a whole argument list |
| `$_` | One node that is not reused |

Rules:

- The pattern must be valid, parseable code in that language.
- Whitespace and line breaks in the matched code do not matter.
- Using the same placeholder twice requires both places to be identical.
- Placeholder names are uppercase (`$A`, `$NAME`, `$$$ARGS`).
- The language is inferred from each file's extension, so a pattern only matches
  in files where it parses.

## Examples

| Goal | Search | Replace |
|------|--------|---------|
| Rename a function at its call sites | `old_name($$$ARGS)` | `new_name($$$ARGS)` |
| Swap two arguments | `assert_eq($A, $B)` | `assert_eq($B, $A)` |
| Find self-comparisons | `$A == $A` | |
| Lua: change a loader | `require($A)` | `import($A)` |
| JS: change the logger | `console.log($$$A)` | `logger.debug($$$A)` |

## Copy-Paste Recipes

Paste the left column into the Search line and the right column into the Replace
line. Open grug-far from a file of that language so the Files Filter matches.
Leave Replace empty to only find the matches.

Always read the preview before applying: a pattern matches by shape, not by
type, so some rewrites are only correct in certain places (see the notes).

### Lua (Neovim config)

| Search | Replace | Note |
|--------|---------|------|
| `vim.loop` | `vim.uv` | Renamed in Neovim 0.10 |
| `vim.tbl_islist($A)` | `vim.islist($A)` | Deprecated name |
| `print(vim.inspect($A))` | `vim.print($A)` | |
| `vim.api.nvim_buf_set_option($BUF, $NAME, $VAL)` | `vim.bo[$BUF][$NAME] = $VAL` | Deprecated API |
| `vim.api.nvim_win_set_option($W, $N, $V)` | `vim.wo[$W][$N] = $V` | Deprecated API |
| `vim.lsp.get_active_clients($$$A)` | `vim.lsp.get_clients($$$A)` | Renamed in Neovim 0.10 |
| `vim.api.nvim_command($A)` | `vim.cmd($A)` | |
| `vim.api.nvim_set_keymap($M, $L, $R, $O)` | `vim.keymap.set($M, $L, $R, $O)` | `vim.keymap.set` defaults to non-recursive |
| `vim.api.nvim_buf_set_keymap($B, $M, $L, $R, $O)` | `vim.keymap.set($M, $L, $R, { buffer = $B })` | Drops the old options table; re-add any you need |
| `unpack($A)` | `table.unpack($A)` | Lua 5.2+ only; Neovim's LuaJIT keeps `unpack` |

### Python

| Search | Replace | Note |
|--------|---------|------|
| `print($$$A)` | `logger.info($$$A)` | Needs a `logger` in scope |
| `$A == None` | `$A is None` | |
| `type($A) == $T` | `isinstance($A, $T)` | Also accepts subclasses |
| `len($A) == 0` | `not $A` | Only for sequences / collections |
| `self.assertEqual($A, $B)` | `assert $A == $B` | unittest to pytest style |
| `self.assertTrue($A)` | `assert $A` | unittest to pytest style |
| `self.assertIsNone($A)` | `assert $A is None` | unittest to pytest style |
| `$A != None` | `$A is not None` | |
| `not $A in $B` | `$A not in $B` | |
| `$A == True` | `$A` | Differs for truthy values that are not `True` |
| `$A.get($K, None)` | `$A.get($K)` | `None` is already the default |
| `open($A).read()` | `Path($A).read_text()` | Needs `from pathlib import Path` |
| `os.path.exists($A)` | `Path($A).exists()` | Needs `from pathlib import Path` |
| `raise Exception($$$A)` | `raise RuntimeError($$$A)` | Callers catching `Exception` still work |

### Rust

| Search | Replace | Note |
|--------|---------|------|
| `$A.unwrap()` | `$A?` | Only where the function returns `Result` / `Option` |
| `$A.len() == 0` | `$A.is_empty()` | |
| `$A.map($F).unwrap_or($D)` | `$A.map_or($D, $F)` | |
| `println!($$$A)` | `tracing::info!($$$A)` | Needs the `tracing` crate |
| `assert!($A == $B)` | `assert_eq!($A, $B)` | Needs `Debug` on both sides |
| `$A.iter().count()` | `$A.len()` | Only for collections with `len()` |
| `$A.filter($F).next()` | `$A.find($F)` | |
| `$A.unwrap_or(Vec::new())` | `$A.unwrap_or_default()` | |
| `String::from($A)` | `$A.to_string()` | Style choice |

### TypeScript / JavaScript

| Search | Replace | Note |
|--------|---------|------|
| `console.log($$$A)` | `logger.debug($$$A)` | Needs a `logger` in scope |
| `$A.indexOf($B) !== -1` | `$A.includes($B)` | |
| `Object.assign({}, $A)` | `{ ...$A }` | |
| `$A && $A.$B` | `$A?.$B` | Result is `undefined` instead of a falsy `$A` |
| `$A == $B` | `$A === $B` | Changes behaviour where types differ |
| `JSON.parse(JSON.stringify($A))` | `structuredClone($A)` | Handles more types; throws on functions |
| `$A !== null && $A !== undefined` | `$A != null` | |
| `$A ? $A : $B` | `$A \|\| $B` | |
| `$A.filter($F)[0]` | `$A.find($F)` | |
| `Math.pow($A, $B)` | `$A ** $B` | Add parentheses if `$A` is a compound expression |
| `parseInt($A)` | `Number.parseInt($A, 10)` | |
| `"" + $A` | `String($A)` | |

### C / C++

| Search | Replace | Note |
|--------|---------|------|
| `NULL` | `nullptr` | C++ only |
| `$A.size() == 0` | `$A.empty()` | |
| `$I++` | `++$I` | Only where the value of the expression is unused |
| `printf($$$A)` | `fmt::print($$$A)` | Needs `{fmt}`; format strings differ |
| `$M.find($K) != $M.end()` | `$M.contains($K)` | C++20 associative containers |
| `$V.push_back($T($$$ARGS))` | `$V.emplace_back($$$ARGS)` | Only when `$T` is the element type |
| `std::make_pair($A, $B)` | `std::pair{$A, $B}` | C++17 |
| `$A == nullptr` | `!$A` | |
| `strlen($A) == 0` | `$A[0] == '\0'` | |

### Go

| Search | Replace | Note |
|--------|---------|------|
| `interface{}` | `any` | Go 1.18+ |
| `time.Now().Sub` | `time.Since` | Matches the method reference, so the call's arguments are kept |

Go call patterns such as `fmt.Println($$$A)` do not match as written: on their
own they parse ambiguously, so ast-grep finds nothing. Use the ripgrep engine
(`<leader>sr`) for those.

### Search-only (leave Replace empty)

| Language | Search | Finds |
|----------|--------|-------|
| any | `$A == $A` | Comparing a value with itself |
| Rust | `$A.unwrap()` | Every unwrap call |
| Rust | `$A.clone()` | Every clone call |
| TypeScript | `$A as any` | Casts to `any` |
| Lua | `vim.cmd($A)` | Every `vim.cmd` call |
| Rust | `dbg!($$$A)` | Leftover debug macros |
| Rust | `$A.expect($M)` | Every `expect` call |
| TypeScript | `debugger` | Leftover debugger statements |
| TypeScript | `Object.keys($A).length === 0` | Empty-object checks |
| C / C++ | `delete $A` | Manual deletes |
| C / C++ | `malloc($A)` | Manual allocations |
| Go | `$A != nil` | Every nil check |
| Go | `if err != nil { return err }` | Errors returned without context |

## Advanced Examples

### Multi-line patterns

The Search and Replace lines accept several lines, so a pattern can be a whole
statement. `$$$BODY` captures any number of statements and keeps their
indentation when the replacement puts it on its own line.

A pattern must be one complete statement or expression. Two separate statements
in a row cannot be matched as one pattern.

**Python: collapse an if/else that returns booleans**

```python
if $A:
    return True
else:
    return False
```
```python
return bool($A)
```

**Python: swallow-an-exception block to `contextlib.suppress`** (needs `import contextlib`)

```python
try:
    $$$BODY
except $E:
    pass
```
```python
with contextlib.suppress($E):
    $$$BODY
```

**Python: append loop to a single `extend`**

```python
for $X in $XS:
    $OUT.append($E)
```
```python
$OUT.extend($E for $X in $XS)
```

**Python: augmented assignment** (the repeated `$X` must be the same on both sides)

```python
$X = $X + $Y
```
```python
$X += $Y
```

**Rust: hand-written error propagation to `?`**

```rust
match $E { Ok($V) => $V, Err($ERR) => return Err($ERR) }
```
```rust
$E?
```

**Rust: `match` on an `Option` to `map`**

```rust
match $E { Some($V) => Some($B), None => None }
```
```rust
$E.map(|$V| $B)
```

**Rust: index loop to `enumerate`** (then replace `v[i]` uses in the body by hand)

```rust
for $I in 0..$V.len() { $$$BODY }
```
```rust
for ($I, _) in $V.iter().enumerate() {
    $$$BODY
}
```

**TypeScript: single-return function to an arrow function**

```typescript
function $NAME($$$PARAMS) { return $E; }
```
```typescript
const $NAME = ($$$PARAMS) => $E;
```

Arrow functions are not hoisted and have no own `this`, so check each match.

**TypeScript: inline sleep to a helper** (needs a `sleep` function)

```typescript
new Promise(($R) => setTimeout($R, $MS))
```
```typescript
sleep($MS)
```

**TypeScript: find empty catch blocks** (search only)

```typescript
try { $$$BODY } catch ($E) {}
```

**C++: owning raw pointer to `unique_ptr`** (needs `<memory>`; changes the variable's type)

```cpp
$T* $V = new $T($$$ARGS);
```
```cpp
auto $V = std::make_unique<$T>($$$ARGS);
```

**C++: redundant null check before `delete`**

```cpp
if ($P != nullptr) { delete $P; }
```
```cpp
delete $P;
```

**C / C++ / Go / TypeScript: if/else returning booleans**

```cpp
if ($C) { return true; } else { return false; }
```
```cpp
return $C;
```

For Go, write it without parentheses and semicolons:
`if $C { return true } else { return false }` and `return $C`.

**Go: wrap a bare returned error**

```go
if $ERR != nil { return $ERR }
```
```go
if $ERR != nil {
	return fmt.Errorf("TODO: %w", $ERR)
}
```

Only matches functions whose sole return value is the error.

**Go: index loop to `range`**

```go
for $I := 0; $I < len($S); $I++ { $$$BODY }
```
```go
for $I := range $S {
	$$$BODY
}
```

**Lua: keymaps with exactly three arguments** (no options table, so no `desc`)

```lua
vim.keymap.set($M, $L, $R)
```
```lua
vim.keymap.set($M, $L, $R, { desc = "TODO" })
```

**Lua: if/else returning booleans**

```lua
if $C then return true else return false end
```
```lua
return $C
```

### Rules engine (conditions on where a match is)

A plain pattern cannot say "only inside a loop" or "unless it is in a test".
The rules engine can. Press `\e` in the grug-far window until the engine reads
`astgrep-rules`; the input becomes a YAML rule, pre-filled with a template.
An optional `fix:` line is the replacement.

Useful keys in a rule:

| Key | Meaning |
|-----|---------|
| `pattern` | Same pattern syntax as above |
| `kind` | Match a tree-sitter node type (see `:InspectTree` for names) |
| `inside` / `has` | The match must be within / must contain another rule |
| `not`, `any`, `all` | Combine rules |
| `stopBy: end` | Look through all ancestors / descendants, not just the nearest |
| `constraints` | Restrict what a placeholder may match, e.g. by `regex` |
| `fix` | Replacement text |

**Rust: `unwrap()` outside the `tests` module**

```yaml
id: unwrap-outside-tests
language: rust
rule:
  pattern: $A.unwrap()
  not:
    inside:
      kind: mod_item
      has:
        field: name
        regex: ^tests$
      stopBy: end
```

**TypeScript: `await` inside a loop**

```yaml
id: await-in-loop
language: typescript
rule:
  pattern: await $A
  inside:
    any:
      - kind: for_statement
      - kind: for_in_statement
      - kind: while_statement
    stopBy: end
```

**Lua: keymaps without a `desc`, however many arguments**

```yaml
id: keymap-without-desc
language: lua
rule:
  pattern: vim.keymap.set($$$ARGS)
  not:
    has:
      kind: field
      has:
        field: name
        regex: ^desc$
      stopBy: end
```

**TypeScript: rewrite only some `console` methods**

```yaml
id: console-to-logger
language: typescript
rule:
  pattern: console.$METHOD($$$ARGS)
constraints:
  METHOD:
    regex: ^(log|info|debug)$
fix: logger.$METHOD($$$ARGS)
```

**Python: `print` calls inside `for` loops**

```yaml
id: print-in-loop
language: python
rule:
  pattern: print($$$A)
  inside:
    kind: for_statement
    stopBy: end
fix: logger.debug($$$A)
```

## When to Use Which Engine

| Use | Engine |
|-----|--------|
| A word, string or regex anywhere, including comments | ripgrep (`<leader>sr`) |
| A code shape: calls, arguments, expressions, statements | ast-grep (`<leader>sA`) |

## Command Line

Mason installs the binary at `~/.local/share/nvim/mason/bin/ast-grep`. That
directory is on Neovim's PATH but not the shell's, so call it by full path (or
add the directory to your shell PATH) to use it outside Neovim:

```sh
ast-grep run --pattern 'require($A)' --lang lua .
ast-grep run --pattern 'require($A)' --rewrite 'import($A)' --lang lua .
```

## Configuration

Located in `lua/plugins/ast-grep.lua`

- Adds `ast-grep` to Mason's `ensure_installed`
- Adds the `<leader>sA` mapping, which opens grug-far with `engine = "astgrep"`

## See Also

- [ast-grep pattern syntax](https://ast-grep.github.io/guide/pattern-syntax.html)
- [ast-grep rule reference](https://ast-grep.github.io/reference/rule.html)
- [grug-far.nvim](https://github.com/MagicDuck/grug-far.nvim)
