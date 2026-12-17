" ==============================================================================
" Vim ftplugin file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" ==============================================================================
scriptencoding utf-8

if exists('b:did_ftplugin')
  finish
endif
let b:did_ftplugin = 1

let s:cpo_save = &cpoptions
set cpoptions&vim

setlocal comments=:#
setlocal commentstring=#\ %s
setlocal iskeyword+=.
setlocal foldmethod=syntax
setlocal expandtab
setlocal shiftwidth=2

if !exists('b:undo_ftplugin')
  let b:undo_ftplugin = ''
endif

let b:undo_ftplugin .= '
      \|setlocal com< cms< isk< fdm< et< sw<
      \'

let &cpoptions = s:cpo_save
unlet s:cpo_save
