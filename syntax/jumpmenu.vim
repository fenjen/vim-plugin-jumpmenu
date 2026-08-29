" syntax/jumpmenu.vim

if exists('b:current_syntax')
  finish
endif

syntax match jumpmenuMark  /^[>]/  nextgroup=jumpmenuCount
syntax match jumpmenuLine  /^[ >]\s*\d\+\s\+\d\+\s\+\d\+/
      \ contains=jumpmenuMark,jumpmenuCount nextgroup=jumpmenuFile skipwhite
syntax match jumpmenuCount /\s\d\+/ contained
syntax match jumpmenuFile  /\f\+/  contained

highlight default link jumpmenuMark  Special
highlight default link jumpmenuCount Number
highlight default link jumpmenuLine  Comment
highlight default link jumpmenuFile  Directory

let b:current_syntax = 'jumpmenu'
