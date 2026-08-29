# jumpmenu.vim

A navigable menu for `:jumps`. Press `g<C-o>`, move with `j`/`k`, press `<CR>` to go.

```
    3    120    0  src/parser.c   return parse_expr(p);
    2     90    0  src/parser.c   static int prec(int op)
    1    120    0  include/ast.h  struct node *ast_new(int kind);
>   0     45    0  src/main.c     run(argv[1]);
    1     20    0  src/main.c     int main(int argc, char **argv)
```

Columns: current-position marker, jump count, line, column, file, line text.
The `>` row is where you are now; rows above it are `CTRL-O` territory, rows
below are `CTRL-I`. The number in the second column is exactly the count you
would have typed by hand.

## Install

_`getjumplist()` requires Vim 8.0.1507+ or Neovim 0.3+_

Copy the `plugin/`, `autoload/` and `syntax/` directories into `~/.vim/`
(or `~/.config/nvim/`).

Or use [vimplug]([vimplug](https://github.com/junegunn/vim-plug)):

```vim
silent! call plug#begin()
silent! Plug 'fenjen/vim-plugin-jumpmenu'
silent! call plug#end()
```

## Usage

| Key        | Action                    |
|------------|---------------------------|
| `g<C-o>`   | open the menu             |
| `j` / `k`  | move                      |
| `<CR>`     | jump to the selected entry|
| `q`, `<Esc>`, `<C-c>` | close, do nothing |

`:JumpMenu` does the same thing.

## Configuration

The default key is `g<C-o>`, claimed only if nothing else has mapped it.
Pick another one with:

```vim
let g:jumpmenu_map = '<F3>'
```

Or turn the default off and map it yourself:

```vim
let g:jumpmenu_default_mapping = 0
nmap <Leader>j <Plug>(jumpmenu)
```

Other options, with defaults:

```vim
let g:jumpmenu_map        = 'g<C-o>'
let g:jumpmenu_name_width = 40   " max width of the file column
let g:jumpmenu_text_width = 60   " max width of the line-text column
let g:jumpmenu_use_popup  = 1    " Vim only: 0 forces a split instead of a popup
```

`:verbose nmap g<C-o>` tells you whether something else has already taken a key.

## How it works

The menu is built from `getjumplist()`. Choosing an entry replays the real
motion — `execute 'normal! 3' . "\<C-o>"` — rather than `:edit`-ing the file
and moving the cursor. That matters: the native motion keeps the jumplist
itself consistent, loads the target buffer the way Vim normally would, and
leaves you able to `CTRL-I` straight back.

The UI is a `popup_menu()` in Vim, a floating window in Neovim 0.5+, and a
bottom split anywhere else.

## Notes

- The jumplist is per-window, so the menu always acts on the window you opened
  it from.
- Line text is only shown for buffers that are already loaded; Vim's own
  `:jumps` behaves the same way, and loading every file just to draw a menu
  would be slow.
- Selecting the `>` row does nothing — you are already there.
- `<Esc>` is mapped in the split/float menu. If your `ttimeoutlen` is very
  large, arrow keys there may feel sluggish; use `q` instead, or drop the
  `<Esc>` mapping in `autoload/jumpmenu.vim`.
