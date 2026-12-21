" ==============================================================================
" Vim indent file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" ==============================================================================
scriptencoding utf-8

if exists('b:did_indent')
  finish
endif
let b:did_indent = 1

setlocal nolisp
setlocal autoindent
setlocal indentexpr=rtorrent#format#indentexpr()
setlocal indentkeys=0#,!^F,o,O,0=},0=),0=)),0=)},\\,\",<=>,*<Return>

let b:undo_indent = '
      \setl lisp< autoindent< indentexpr< indentkeys<|'
