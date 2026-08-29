" plugin/jumpmenu.vim -- a navigable menu for the jumplist

if exists('g:loaded_jumpmenu')
  finish
endif
let g:loaded_jumpmenu = 1

if !exists('*getjumplist')
  echohl WarningMsg
  echomsg 'jumpmenu: needs Vim 8.0.1507+ or Neovim 0.3+ (getjumplist())'
  echohl NONE
  finish
endif

let s:save_cpo = &cpoptions
set cpoptions&vim

command! -bar JumpMenu call jumpmenu#open()

nnoremap <silent> <Plug>(jumpmenu) :<C-u>call jumpmenu#open()<CR>

" The default mapping.  Override the key from your vimrc with
"   let g:jumpmenu_map = '<F3>'
" or turn it off entirely with
"   let g:jumpmenu_default_mapping = 0
" Either way <Plug>(jumpmenu) is always available to map yourself.
let s:key = get(g:, 'jumpmenu_map', 'g<C-o>')
if get(g:, 'jumpmenu_default_mapping', 1)
      \ && !empty(s:key)
      \ && !hasmapto('<Plug>(jumpmenu)', 'n')
      \ && empty(maparg(s:key, 'n'))
  execute 'nmap' s:key '<Plug>(jumpmenu)'
endif
unlet s:key

let &cpoptions = s:save_cpo
unlet s:save_cpo
