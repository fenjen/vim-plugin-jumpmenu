" plugin/jumpmenu.vim -- a navigable menu for the jumplist, changelist and marks

if exists('g:loaded_jumpmenu')
  finish
endif
let g:loaded_jumpmenu = 1

if !exists('*getjumplist') || !exists('*getchangelist')
  echohl WarningMsg
  echomsg 'jumpmenu: needs Vim 8.0.1507+ or Neovim 0.3+'
  echohl NONE
  finish
endif

let s:save_cpo = &cpoptions
set cpoptions&vim

command! -bar -nargs=? -complete=customlist,jumpmenu#complete
      \ JumpMenu call jumpmenu#open(<q-args>)

nnoremap <silent> <Plug>(jumpmenu)         :<C-u>call jumpmenu#open()<CR>
nnoremap <silent> <Plug>(jumpmenu-jumps)   :<C-u>call jumpmenu#open('jumps')<CR>
nnoremap <silent> <Plug>(jumpmenu-changes) :<C-u>call jumpmenu#open('changes')<CR>
nnoremap <silent> <Plug>(jumpmenu-marks)   :<C-u>call jumpmenu#open('marks')<CR>

" Claim a key only if it is free and nothing is already mapped to the target.
function! s:map(key, plug) abort
  if !empty(a:key) && !hasmapto(a:plug, 'n') && empty(maparg(a:key, 'n'))
    execute 'nmap' a:key a:plug
  endif
endfunction

if get(g:, 'jumpmenu_default_mapping', 1)
  call s:map(get(g:, 'jumpmenu_map',         'g<C-o>'), '<Plug>(jumpmenu)')
  call s:map(get(g:, 'jumpmenu_map_jumps',   ''),       '<Plug>(jumpmenu-jumps)')
  call s:map(get(g:, 'jumpmenu_map_changes', ''),       '<Plug>(jumpmenu-changes)')
  call s:map(get(g:, 'jumpmenu_map_marks',   ''),       '<Plug>(jumpmenu-marks)')
endif

let &cpoptions = s:save_cpo
unlet s:save_cpo
