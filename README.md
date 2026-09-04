# jumpmenu.vim

A navigable menu for Vim's three position lists: the **jumplist**, the
**changelist** and your **marks**. Press `g<C-o>`, move with `j`/`k` (or `↓`/`↑`), switch
list with `h`/`l` (or `←`/`→`), press `<CR>` to go.

```
 < [jumps]   changes   marks  >
   4^O     120    0  src/parser.c    return parse_expr(p);
   3^O      90    0  src/parser.c    static int prec(int op)
   2^O     120    0  include/ast.h   struct node *ast_new(int kind);
   1^O      45    0  src/main.c      run(argv[1]);
 >          20    0  src/main.c      int main(int argc, char **argv)
```

The first column is the keystroke that performs the jump — `3^O`, `2g;`,
`` `a `` — so the menu is also a reminder of the native command. Then line,
column, file, and the text of that line.

## Install

Copy `plugin/`, `autoload/` and `syntax/` into `~/.vim/` (Neovim:
`~/.config/nvim/`, Windows: `~/vimfiles/`), or drop the whole directory into
`pack/plugins/start/`.

Needs Vim 8.0.1507+ or Neovim 0.3+. The marks view additionally needs
`getmarklist()` (Vim 8.2.0759+, Neovim 0.6+); without it the menu silently
offers just jumps and changes.

## Usage

| Key                  | Action                          |
|----------------------|---------------------------------|
| `g<C-o>`             | open the menu                   |
| `j` / `k`            | move the selection              |
| `←` / `→`, `h` / `l` | switch between the three lists  |
| `<CR>`               | go to the selected entry        |
| `q`, `<Esc>`, `<C-c>`| close, do nothing               |

`:JumpMenu` opens the same thing; `:JumpMenu changes` (with completion) opens a
specific list.

By default the menu reopens on whichever list you used last. Set
`g:jumpmenu_sticky = 0` to always start on jumps.

## The three lists

**jumps** — where you have been. Populated by real jump motions (`G`, `/`,
`n`, `%`, `{`, `` ` ``, `:edit`, tag jumps), not by `hjkl`, `w`, or scrolling.
Activated with `<C-o>` / `<C-i>`.

**changes** — where you have edited, in the current buffer only. Activated with
`g;` / `g,`. A new entry appears when a new undo block starts, so a run of
edits inside one insert session counts once.

**marks** — lowercase marks from every loaded buffer (current buffer first),
then global `A`–`Z` and the numbered `0`–`9` viminfo marks. Activated with
`` ` ``.

## Configuration

```vim
let g:jumpmenu_map         = 'g<C-o>'  " the one key that opens the menu
let g:jumpmenu_map_jumps   = ''        " optional direct keys, e.g. '<F3>'
let g:jumpmenu_map_changes = ''        "                        e.g. '<F4>'
let g:jumpmenu_map_marks   = ''        "                        e.g. '<F5>'
let g:jumpmenu_sticky      = 1         " reopen on the last used list
let g:jumpmenu_marks       = 'abc...XYZ0123456789'  " which marks to show
let g:jumpmenu_marks_scope = 'loaded'  " or 'buffer' for this buffer only
let g:jumpmenu_name_width  = 40        " max width of the file column
let g:jumpmenu_text_width  = 60        " max width of the line-text column
let g:jumpmenu_use_popup   = 1         " Vim only: 0 forces a split
```

A key is claimed only if it is free. `:verbose nmap g<C-o>` shows what has it.
To map things yourself:

```vim
let g:jumpmenu_default_mapping = 0
nmap <Leader>j <Plug>(jumpmenu)
nmap <F4>      <Plug>(jumpmenu-changes)
```

## How it works

Choosing an entry replays the real motion — `execute 'normal! 3' . "\<C-o>"`,
`2g;`, `` `a `` — rather than `:edit`-ing a file and moving the cursor. The
native motions keep the lists themselves consistent, load target buffers the
way Vim normally would, and leave you able to jump straight back.

All three lists are collected when the menu opens, while your own window and
buffer are still current. This matters: the changelist and local marks are
buffer-relative, and reading them after the menu's scratch buffer is focused
would return the scratch buffer's lists. Switching with `←`/`→` therefore only
swaps what is displayed; nothing is re-read.

The UI is `popup_menu()` in Vim (with a filter that handles `←`/`→` and
delegates everything else to `popup_filter_menu()`), a floating window in
Neovim 0.5+, and a bottom split anywhere else.

## Notes

- The lists are per-window (jumps) or per-buffer (changes, local marks), so the
  menu always acts on the window you opened it from.
- A lowercase mark in another buffer needs that buffer to be current before
  `` ` `` works, so those rows do a `:buffer` first. That is one thing you
  cannot do with a single native keystroke, and the only place where the first
  column is not literally typeable.
- Line text is shown only for buffers that are already loaded, as `:jumps` does.
- Selecting the `>` row does nothing — you are already there.
- Empty lists show a placeholder row rather than an empty menu.
