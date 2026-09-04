" syntax/jumpmenu.vim

if exists('b:current_syntax')
  finish
endif

syntax match jumpmenuLine  /^[ >] \S*\s\+\d\+\s\+\d\+/
      \ contains=jumpmenuMark,jumpmenuKeys nextgroup=jumpmenuFile skipwhite
syntax match jumpmenuMark  /^>/          contained
syntax match jumpmenuKeys  /^[ >] \S\+/  contained contains=jumpmenuMark
syntax match jumpmenuFile  /\f\+/        contained
syntax match jumpmenuEmpty /^  (.*)$/

highlight default link jumpmenuMark  Special
highlight default link jumpmenuKeys  Identifier
highlight default link jumpmenuLine  Comment
highlight default link jumpmenuFile  Directory
highlight default link jumpmenuEmpty Comment

let b:current_syntax = 'jumpmenu'
