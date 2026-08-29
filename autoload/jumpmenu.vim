" autoload/jumpmenu.vim -- a navigable menu for the jumplist

let s:save_cpo = &cpoptions
set cpoptions&vim

" State for the menu that is currently open.
let s:menu = {'bufnr': -1}

" ---------------------------------------------------------------- formatting

function! s:name_of(bufnr, filename) abort
  let l:name = a:filename
  if empty(l:name)
    let l:name = bufname(a:bufnr)
  endif
  if empty(l:name)
    return printf('[buffer %d]', a:bufnr)
  endif
  return fnamemodify(l:name, ':~:.')
endfunction

" Text of the jumped-to line, but only for buffers that are already loaded:
" loading a file just to render the menu would be far too slow.
function! s:text_of(bufnr, lnum) abort
  if !bufloaded(a:bufnr)
    return ''
  endif
  let l:lines = getbufline(a:bufnr, a:lnum)
  return empty(l:lines) ? '' : substitute(l:lines[0], '^\s\+', '', '')
endfunction

" Keep the tail of a path, the interesting part.
function! s:truncate_head(str, max) abort
  if a:max <= 1 || strchars(a:str) <= a:max
    return a:str
  endif
  return '<' . strcharpart(a:str, strchars(a:str) - a:max + 1)
endfunction

" Keep the head of a line of text.
function! s:truncate_tail(str, max) abort
  if a:max <= 1 || strchars(a:str) <= a:max
    return a:str
  endif
  return strcharpart(a:str, 0, a:max - 1) . '>'
endfunction

function! s:pad(str, width) abort
  let l:n = a:width - strdisplaywidth(a:str)
  return l:n > 0 ? a:str . repeat(' ', l:n) : a:str
endfunction

" ----------------------------------------------------------------- collecting

" Returns [rows, idx].  Each row mirrors one line of :jumps and carries the
" index of the entry in the jumplist ( -1 for the synthetic "you are here"
" row that :jumps prints when the cursor sits past the newest entry).
function! s:collect() abort
  let [l:jumps, l:idx] = getjumplist()
  let l:rows = []
  for l:i in range(len(l:jumps))
    let l:e = l:jumps[l:i]
    call add(l:rows, {
          \ 'index': l:i,
          \ 'mark':  l:i == l:idx ? '>' : ' ',
          \ 'cnt':   abs(l:idx - l:i),
          \ 'lnum':  l:e.lnum,
          \ 'col':   l:e.col,
          \ 'name':  s:name_of(l:e.bufnr, get(l:e, 'filename', '')),
          \ 'text':  s:text_of(l:e.bufnr, l:e.lnum),
          \ })
  endfor
  if l:idx >= len(l:jumps)
    call add(l:rows, {
          \ 'index': -1,
          \ 'mark':  '>',
          \ 'cnt':   0,
          \ 'lnum':  line('.'),
          \ 'col':   col('.') - 1,
          \ 'name':  s:name_of(bufnr('%'), ''),
          \ 'text':  s:text_of(bufnr('%'), line('.')),
          \ })
  endif
  return [l:rows, l:idx]
endfunction

function! s:render(rows) abort
  let l:namemax = get(g:, 'jumpmenu_name_width', 40)
  let l:textmax = get(g:, 'jumpmenu_text_width', 60)
  let l:width = 0
  for l:r in a:rows
    let l:r.name = s:truncate_head(l:r.name, l:namemax)
    let l:width = max([l:width, strdisplaywidth(l:r.name)])
  endfor
  let l:lines = []
  for l:r in a:rows
    let l:line = printf('%s %3d %6d %4d  %s',
          \ l:r.mark, l:r.cnt, l:r.lnum, l:r.col, s:pad(l:r.name, l:width))
    if !empty(l:r.text)
      let l:line .= '  ' . s:truncate_tail(l:r.text, l:textmax)
    endif
    call add(l:lines, substitute(l:line, '\s\+$', '', ''))
  endfor
  return l:lines
endfunction

" ---------------------------------------------------------------- the jumping

" Move by a relative number of CTRL-O / CTRL-I presses, exactly what the
" "jump" column of :jumps means.  Replaying the real motions (rather than
" :edit + cursor()) keeps the jumplist itself intact.
function! s:jump(row) abort
  if empty(a:row) || get(a:row, 'index', -1) < 0
    return
  endif
  if !win_gotoid(get(s:menu, 'winid', 0))
    return
  endif
  let l:delta = a:row.index - s:menu.idx
  if l:delta == 0
    return
  endif
  let l:key = l:delta > 0 ? "\<C-i>" : "\<C-o>"
  execute 'normal! ' . abs(l:delta) . l:key
  silent! normal! zv
endfunction

" ------------------------------------------------------------------ popup, UI

function! s:open_popup(lines, sel) abort
  let l:id = popup_menu(a:lines, {
        \ 'title': ' jumplist ',
        \ 'callback': function('s:on_popup_choice'),
        \ 'maxheight': max([5, &lines - 8]),
        \ 'minwidth': 30,
        \ })
  " Pre-select the current position; popup_filter_menu() tracks the cursor.
  call win_execute(l:id, 'call cursor(' . (a:sel + 1) . ', 1)')
endfunction

function! s:on_popup_choice(id, result) abort
  if a:result > 0
    call s:jump(get(s:menu.rows, a:result - 1, {}))
  endif
endfunction

" ---------------------------------------------------- floating / split window

function! s:open_float(lines) abort
  let l:buf = nvim_create_buf(v:false, v:true)
  call nvim_buf_set_lines(l:buf, 0, -1, v:false, a:lines)
  let l:height = min([len(a:lines), max([5, &lines - 8])])
  let l:width = 30
  for l:line in a:lines
    let l:width = max([l:width, strdisplaywidth(l:line)])
  endfor
  let l:width = min([l:width + 1, &columns - 6])
  let l:opts = {
        \ 'relative': 'editor',
        \ 'width':    l:width,
        \ 'height':   l:height,
        \ 'row':      max([(&lines - l:height) / 2 - 2, 0]),
        \ 'col':      max([(&columns - l:width) / 2, 0]),
        \ 'style':    'minimal',
        \ 'border':   'rounded',
        \ }
  if has('nvim-0.9')
    let l:opts.title = ' jumplist '
    let l:opts.title_pos = 'center'
  endif
  call nvim_open_win(l:buf, v:true, l:opts)
endfunction

function! s:open_window(lines, sel) abort
  if has('nvim-0.5')
    call s:open_float(a:lines)
  else
    execute 'botright ' . min([max([len(a:lines), 3]), 15]) . 'new'
    call setline(1, a:lines)
  endif
  let s:menu.bufnr = bufnr('%')
  call s:setup_buffer(a:sel)
endfunction

function! s:setup_buffer(sel) abort
  setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted
  setlocal nowrap nolist nonumber norelativenumber cursorline nomodifiable
  silent! setlocal signcolumn=no
  setlocal statusline=\ jumplist\ \ <CR>\ jump\ \ q\ close
  let &l:filetype = 'jumpmenu'
  call cursor(a:sel + 1, 1)

  nnoremap <buffer> <silent> <CR>           :<C-u>call jumpmenu#accept()<CR>
  nnoremap <buffer> <silent> <2-LeftMouse>  :<C-u>call jumpmenu#accept()<CR>
  nnoremap <buffer> <silent> q              :<C-u>call jumpmenu#cancel()<CR>
  nnoremap <buffer> <silent> <Esc>          :<C-u>call jumpmenu#cancel()<CR>
  nnoremap <buffer> <silent> <C-c>          :<C-u>call jumpmenu#cancel()<CR>

  augroup jumpmenu_buffer
    autocmd! * <buffer>
    autocmd BufLeave,WinLeave <buffer> call jumpmenu#cancel()
  augroup END
endfunction

function! s:close() abort
  let l:bufnr = get(s:menu, 'bufnr', -1)
  if l:bufnr <= 0
    return
  endif
  let s:menu.bufnr = -1
  for l:winid in win_findbuf(l:bufnr)
    if win_gotoid(l:winid) && winnr('$') > 1
      close!
    endif
  endfor
  call win_gotoid(get(s:menu, 'winid', 0))
endfunction

" ---------------------------------------------------------------- public API

function! jumpmenu#accept() abort
  let l:row = get(get(s:menu, 'rows', []), line('.') - 1, {})
  call s:close()
  call s:jump(l:row)
endfunction

function! jumpmenu#cancel() abort
  call s:close()
endfunction

function! jumpmenu#open() abort
  let [l:rows, l:idx] = s:collect()
  if empty(l:rows)
    echohl WarningMsg | echomsg 'jumpmenu: the jumplist is empty' | echohl NONE
    return
  endif
  let l:lines = s:render(l:rows)
  let s:menu = {'rows': l:rows, 'idx': l:idx, 'winid': win_getid(), 'bufnr': -1}
  let l:sel = min([l:idx, len(l:rows) - 1])
  if !has('nvim') && exists('*popup_menu') && get(g:, 'jumpmenu_use_popup', 1)
    call s:open_popup(l:lines, l:sel)
  else
    call s:open_window(l:lines, l:sel)
  endif
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
