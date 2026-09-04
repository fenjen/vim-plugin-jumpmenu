" autoload/jumpmenu.vim -- a navigable menu for the jumplist, changelist and marks

let s:save_cpo = &cpoptions
set cpoptions&vim

let s:sources = ['jumps', 'changes']
if exists('*getmarklist')
  call add(s:sources, 'marks')
endif

let s:last = 'jumps'
let s:menu = {'bufnr': -1, 'popup': 0}

" ---------------------------------------------------------------- formatting

function! s:name_of(bufnr, filename) abort
  let l:name = a:filename
  if empty(l:name) && a:bufnr > 0
    let l:name = bufname(a:bufnr)
  endif
  if empty(l:name)
    return a:bufnr > 0 ? printf('[buffer %d]', a:bufnr) : ''
  endif
  return fnamemodify(l:name, ':~:.')
endfunction

" Text of the target line, but only for buffers that are already loaded:
" loading a file just to render the menu would be far too slow.
function! s:text_of(bufnr, lnum) abort
  if a:bufnr <= 0 || !bufloaded(a:bufnr)
    return ''
  endif
  let l:lines = getbufline(a:bufnr, a:lnum)
  return empty(l:lines) ? '' : substitute(l:lines[0], '^\s\+', '', '')
endfunction

function! s:truncate_head(str, max) abort
  if a:max <= 1 || strchars(a:str) <= a:max
    return a:str
  endif
  return '<' . strcharpart(a:str, strchars(a:str) - a:max + 1)
endfunction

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
"
" Every row carries the keystroke that performs it, which is also what the
" first column shows.  Rows of kind 'here' or 'none' are inert.

function! s:here_row() abort
  return {'kind': 'here', 'keys': '', 'mark': '>', 'delta': 0,
        \ 'bufnr': bufnr('%'), 'lnum': line('.'), 'col': col('.') - 1,
        \ 'name': s:name_of(bufnr('%'), ''), 'text': s:text_of(bufnr('%'), line('.'))}
endfunction

function! s:empty_row(text) abort
  return {'kind': 'none', 'keys': '', 'mark': ' ', 'delta': 0,
        \ 'bufnr': 0, 'lnum': 0, 'col': 0, 'name': '', 'text': a:text}
endfunction

" delta < 0 is older (CTRL-O, g;), delta > 0 is newer (CTRL-I, g,)
function! s:keys_for(delta, back, fwd) abort
  if a:delta == 0
    return ''
  endif
  return abs(a:delta) . (a:delta < 0 ? a:back : a:fwd)
endfunction

function! s:collect_jumps() abort
  let [l:list, l:idx] = getjumplist()
  let l:rows = []
  for l:i in range(len(l:list))
    let l:e = l:list[l:i]
    let l:d = l:i - l:idx
    call add(l:rows, {
          \ 'kind':  l:d == 0 ? 'here' : 'jump',
          \ 'delta': l:d,
          \ 'keys':  s:keys_for(l:d, '^O', '^I'),
          \ 'mark':  l:d == 0 ? '>' : ' ',
          \ 'bufnr': l:e.bufnr, 'lnum': l:e.lnum, 'col': l:e.col,
          \ 'name':  s:name_of(l:e.bufnr, get(l:e, 'filename', '')),
          \ 'text':  s:text_of(l:e.bufnr, l:e.lnum)})
  endfor
  if l:idx >= len(l:list)
    call add(l:rows, s:here_row())
  endif
  if empty(l:rows)
    return [[s:empty_row('(jumplist is empty)')], 0]
  endif
  return [l:rows, min([l:idx, len(l:rows) - 1])]
endfunction

function! s:collect_changes() abort
  let [l:list, l:idx] = getchangelist()
  let l:bufnr = bufnr('%')
  let l:name = s:name_of(l:bufnr, '')
  let l:rows = []
  for l:i in range(len(l:list))
    let l:e = l:list[l:i]
    let l:d = l:i - l:idx
    call add(l:rows, {
          \ 'kind':  l:d == 0 ? 'here' : 'change',
          \ 'delta': l:d,
          \ 'keys':  s:keys_for(l:d, 'g;', 'g,'),
          \ 'mark':  l:d == 0 ? '>' : ' ',
          \ 'bufnr': l:bufnr, 'lnum': l:e.lnum, 'col': l:e.col,
          \ 'name':  l:name,
          \ 'text':  s:text_of(l:bufnr, l:e.lnum)})
  endfor
  if l:idx >= len(l:list)
    call add(l:rows, s:here_row())
  endif
  if empty(l:rows)
    return [[s:empty_row('(no changes in this buffer)')], 0]
  endif
  return [l:rows, min([l:idx, len(l:rows) - 1])]
endfunction

function! s:mark_row(name, bufnr, file, lnum, col) abort
  return {'kind': 'mark', 'markname': a:name, 'keys': '`' . a:name,
        \ 'mark': ' ', 'delta': 0,
        \ 'bufnr': a:bufnr, 'lnum': a:lnum, 'col': a:col,
        \ 'name': s:name_of(a:bufnr, a:file),
        \ 'text': s:text_of(a:bufnr, a:lnum)}
endfunction

function! s:by_name(a, b) abort
  return a:a.markname ==# a:b.markname ? 0 : (a:a.markname ># a:b.markname ? 1 : -1)
endfunction

" Local marks live in a buffer, so they are collected per buffer: the current
" one first, then every other loaded buffer.  Global marks come last.
function! s:collect_marks() abort
  let l:want = get(g:, 'jumpmenu_marks',
        \ 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789')
  let l:cur = bufnr('%')
  let l:bufs = [l:cur]
  if get(g:, 'jumpmenu_marks_scope', 'loaded') ==# 'loaded'
    for l:info in getbufinfo({'bufloaded': 1})
      if l:info.bufnr != l:cur
        call add(l:bufs, l:info.bufnr)
      endif
    endfor
  endif

  let l:rows = []
  for l:b in l:bufs
    let l:group = []
    for l:m in getmarklist(l:b)
      let l:nm = strpart(l:m.mark, 1)
      if l:nm !~# '^\l$' || stridx(l:want, l:nm) < 0
        continue
      endif
      call add(l:group, s:mark_row(l:nm, l:b, '', l:m.pos[1], l:m.pos[2] - 1))
    endfor
    call extend(l:rows, sort(l:group, function('s:by_name')))
  endfor

  let l:group = []
  for l:m in getmarklist()
    let l:nm = strpart(l:m.mark, 1)
    if l:nm !~# '^[A-Z0-9]$' || stridx(l:want, l:nm) < 0
      continue
    endif
    let l:b = l:m.pos[0]
    if l:b > 0 && !bufexists(l:b)
      let l:b = 0
    endif
    call add(l:group, s:mark_row(l:nm, l:b, get(l:m, 'file', ''),
          \ l:m.pos[1], l:m.pos[2] - 1))
  endfor
  call extend(l:rows, sort(l:group, function('s:by_name')))

  if empty(l:rows)
    return [[s:empty_row('(no marks set)')], 0]
  endif
  return [l:rows, 0]
endfunction

" ------------------------------------------------------------------ rendering

function! s:render(rows, keyw, namew) abort
  let l:textmax = get(g:, 'jumpmenu_text_width', 60)
  let l:lines = []
  for l:r in a:rows
    if l:r.kind ==# 'none'
      call add(l:lines, '  ' . l:r.text)
      continue
    endif
    let l:line = printf('%s %s %6d %4d  %s', l:r.mark, s:pad(l:r.keys, a:keyw),
          \ l:r.lnum, l:r.col, s:pad(l:r.name, a:namew))
    if !empty(l:r.text)
      let l:line .= '  ' . s:truncate_tail(l:r.text, l:textmax)
    endif
    call add(l:lines, substitute(l:line, '\s\+$', '', ''))
  endfor
  return l:lines
endfunction

function! s:title(source) abort
  let l:parts = []
  for l:s in s:sources
    call add(l:parts, l:s ==# a:source ? '[' . l:s . ']' : ' ' . l:s . ' ')
  endfor
  return ' < ' . join(l:parts, ' ') . ' > '
endfunction

" ---------------------------------------------------------------- the jumping

function! s:activate(row) abort
  if empty(a:row) || index(['jump', 'change', 'mark'], get(a:row, 'kind', '')) < 0
    return
  endif
  if !win_gotoid(get(s:menu, 'winid', 0))
    return
  endif
  try
    if a:row.kind ==# 'jump'
      execute 'normal! ' . abs(a:row.delta) . (a:row.delta > 0 ? "\<C-i>" : "\<C-o>")
    elseif a:row.kind ==# 'change'
      execute 'normal! ' . abs(a:row.delta) . (a:row.delta > 0 ? 'g,' : 'g;')
    else
      " A lowercase mark is local to its buffer, so it can only be reached
      " once that buffer is current.  Uppercase and numbered marks jump on
      " their own.
      if a:row.markname =~# '^\l$' && a:row.bufnr > 0 && a:row.bufnr != bufnr('%')
        execute 'buffer' a:row.bufnr
      endif
      execute 'normal! `' . a:row.markname
    endif
  catch /^Vim\%((\a\+)\)\=:E/
    echohl ErrorMsg
    echomsg 'jumpmenu: ' . matchstr(v:exception, 'E\d\+:.*')
    echohl NONE
    return
  endtry
  silent! normal! zv
endfunction

" ------------------------------------------------------------------ popup, UI

function! s:open_popup() abort
  let l:src = s:menu.source
  let l:id = popup_menu(s:menu.lines[l:src], {
        \ 'title': s:title(l:src),
        \ 'filter': function('s:popup_filter'),
        \ 'callback': function('s:on_choice'),
        \ 'maxheight': max([5, &lines - 8]),
        \ 'minwidth': s:menu.width,
        \ 'maxwidth': s:menu.width,
        \ })
  let s:menu.popup = l:id
  call s:select(s:menu.data[l:src][1])
endfunction

function! s:popup_filter(id, key) abort
  if a:key ==# "\<Right>" || a:key ==# 'l'
    call s:switch(1)
    return 1
  elseif a:key ==# "\<Left>" || a:key ==# 'h'
    call s:switch(-1)
    return 1
  endif
  return popup_filter_menu(a:id, a:key)
endfunction

function! s:on_choice(id, result) abort
  let s:menu.popup = 0
  if a:result > 0
    call s:activate(get(s:menu.data[s:menu.source][0], a:result - 1, {}))
  endif
endfunction

" ---------------------------------------------------- floating / split window

function! s:open_float() abort
  let l:buf = nvim_create_buf(v:false, v:true)
  call nvim_buf_set_lines(l:buf, 0, -1, v:false, s:menu.lines[s:menu.source])
  let l:height = min([s:menu.height, max([5, &lines - 8])])
  let l:width = min([s:menu.width + 1, &columns - 6])
  let s:menu.floatcfg = {
        \ 'relative': 'editor',
        \ 'width':    l:width,
        \ 'height':   l:height,
        \ 'row':      max([(&lines - l:height) / 2 - 2, 0]),
        \ 'col':      max([(&columns - l:width) / 2, 0]),
        \ 'style':    'minimal',
        \ 'border':   'rounded',
        \ }
  if has('nvim-0.9')
    let s:menu.floatcfg.title = s:title(s:menu.source)
    let s:menu.floatcfg.title_pos = 'center'
  endif
  call nvim_open_win(l:buf, v:true, s:menu.floatcfg)
  let s:menu.float = 1
endfunction

function! s:open_window() abort
  if has('nvim-0.5')
    call s:open_float()
  else
    execute 'botright ' . min([max([s:menu.height, 3]), 15]) . 'new'
    call setline(1, s:menu.lines[s:menu.source])
  endif
  let s:menu.bufnr = bufnr('%')
  call s:setup_buffer()
endfunction

function! s:setup_buffer() abort
  setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted
  setlocal nowrap nolist nonumber norelativenumber cursorline nomodifiable
  silent! setlocal signcolumn=no
  let &l:filetype = 'jumpmenu'
  call s:set_title()
  call s:select(s:menu.data[s:menu.source][1])

  nnoremap <buffer> <silent> <CR>          :<C-u>call jumpmenu#accept()<CR>
  nnoremap <buffer> <silent> <2-LeftMouse> :<C-u>call jumpmenu#accept()<CR>
  nnoremap <buffer> <silent> q             :<C-u>call jumpmenu#cancel()<CR>
  nnoremap <buffer> <silent> <Esc>         :<C-u>call jumpmenu#cancel()<CR>
  nnoremap <buffer> <silent> <C-c>         :<C-u>call jumpmenu#cancel()<CR>
  nnoremap <buffer> <silent> <Right>       :<C-u>call jumpmenu#next()<CR>
  nnoremap <buffer> <silent> l             :<C-u>call jumpmenu#next()<CR>
  nnoremap <buffer> <silent> <Left>        :<C-u>call jumpmenu#prev()<CR>
  nnoremap <buffer> <silent> h             :<C-u>call jumpmenu#prev()<CR>

  augroup jumpmenu_buffer
    autocmd! * <buffer>
    autocmd BufLeave,WinLeave <buffer> call jumpmenu#cancel()
  augroup END
endfunction

function! s:set_title() abort
  let l:title = s:title(s:menu.source)
  if get(s:menu, 'float', 0) && has('nvim-0.9')
    let s:menu.floatcfg.title = l:title
    silent! call nvim_win_set_config(win_getid(), s:menu.floatcfg)
  else
    let &l:statusline = l:title . '  <CR> go   q close'
  endif
endfunction

function! s:select(lnum) abort
  if s:menu.popup
    call win_execute(s:menu.popup, 'call cursor(' . (a:lnum + 1) . ', 1)')
  else
    call cursor(a:lnum + 1, 1)
  endif
endfunction

" Switching source only swaps what is displayed: every list was collected up
" front, while the user's own window was still current.
function! s:switch(step) abort
  if empty(get(s:menu, 'data', {}))
    return
  endif
  let l:i = index(s:sources, s:menu.source)
  let s:menu.source = s:sources[(l:i + a:step + len(s:sources)) % len(s:sources)]
  let s:last = s:menu.source
  let l:src = s:menu.source
  if s:menu.popup
    call popup_settext(s:menu.popup, s:menu.lines[l:src])
    call popup_setoptions(s:menu.popup, {'title': s:title(l:src),
          \ 'minwidth': s:menu.width, 'maxwidth': s:menu.width})
  else
    setlocal modifiable
    silent keepjumps %delete _
    call setline(1, s:menu.lines[l:src])
    setlocal nomodifiable
    call s:set_title()
  endif
  call s:select(s:menu.data[l:src][1])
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

function! jumpmenu#next() abort
  call s:switch(1)
endfunction

function! jumpmenu#prev() abort
  call s:switch(-1)
endfunction

function! jumpmenu#accept() abort
  let l:row = get(s:menu.data[s:menu.source][0], line('.') - 1, {})
  call s:close()
  call s:activate(l:row)
endfunction

function! jumpmenu#cancel() abort
  call s:close()
endfunction

function! jumpmenu#complete(lead, ...) abort
  return filter(copy(s:sources), 'stridx(v:val, a:lead) == 0')
endfunction

function! jumpmenu#open(...) abort
  let l:source = a:0 && !empty(a:1) ? a:1
        \ : (get(g:, 'jumpmenu_sticky', 1) ? s:last : 'jumps')
  if index(s:sources, l:source) < 0
    echohl ErrorMsg
    echomsg 'jumpmenu: unknown source ' . string(l:source)
          \ . ' (try ' . join(s:sources, ', ') . ')'
    echohl NONE
    return
  endif

  " Collect every list now, while the user's window and buffer are still
  " current: the changelist and local marks are buffer-relative and would
  " otherwise be read from the menu's own scratch buffer.
  let l:data = {'jumps': s:collect_jumps(), 'changes': s:collect_changes()}
  if index(s:sources, 'marks') >= 0
    let l:data.marks = s:collect_marks()
  endif

  " One shared set of column widths, so the menu keeps still while you switch.
  let l:namemax = get(g:, 'jumpmenu_name_width', 40)
  let l:keyw = 1
  let l:namew = 1
  for l:src in s:sources
    for l:r in l:data[l:src][0]
      let l:r.name = s:truncate_head(l:r.name, l:namemax)
      let l:keyw = max([l:keyw, strdisplaywidth(l:r.keys)])
      let l:namew = max([l:namew, strdisplaywidth(l:r.name)])
    endfor
  endfor

  let l:lines = {}
  let l:width = 20
  let l:height = 1
  for l:src in s:sources
    let l:lines[l:src] = s:render(l:data[l:src][0], l:keyw, l:namew)
    let l:height = max([l:height, len(l:lines[l:src])])
    for l:line in l:lines[l:src]
      let l:width = max([l:width, strdisplaywidth(l:line)])
    endfor
  endfor
  let l:width = max([l:width, strdisplaywidth(s:title(l:source)) + 2])
  let l:width = min([l:width, &columns - 8])

  let s:menu = {'data': l:data, 'lines': l:lines, 'source': l:source,
        \ 'width': l:width, 'height': l:height,
        \ 'winid': win_getid(), 'bufnr': -1, 'popup': 0, 'float': 0}
  let s:last = l:source

  if !has('nvim') && exists('*popup_menu') && get(g:, 'jumpmenu_use_popup', 1)
    call s:open_popup()
  else
    call s:open_window()
  endif
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
