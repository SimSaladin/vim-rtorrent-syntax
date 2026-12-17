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

let s:keepcpo = &cpoptions
set cpoptions&vim

if !exists('b:undo_ftplugin')
  let b:undo_ftplugin = ''
endif

setlocal comments=n:#,nfb:*,nfb:-,nfb:+,nf:>>>,nf:>>,nf:>
setlocal commentstring=#\ %s

setlocal iskeyword+=.
setlocal formatexpr=rtorrent#format#expr()
"setlocal omnifunc=rtorrent#omnifunc()

if get(g:, 'rtorrent_recommended_style', 1)
  setlocal expandtab tabstop=4 sts=-1 shiftwidth=4
endif

let b:undo_ftplugin .= '
      \|setl comments< commentstring< iskeyword< tabstop< sts< expandtab< shiftwidth<
      \|setl formatexpr< omnifunc<
      \'

if has('folding')
  setlocal foldmethod=syntax
  setlocal foldtext=rtorrent#fold#text()
  let b:undo_ftplugin .= '|setl foldmethod< foldtext<'
endif

let &cpoptions = s:keepcpo
unlet s:keepcpo
