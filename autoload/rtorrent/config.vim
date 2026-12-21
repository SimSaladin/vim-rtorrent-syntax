" ==============================================================================
" ~/vim-rtorrent-syntax/autoload/rtorrent/config.vim
" First Created: 21 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================
scriptencoding utf-8

" rtorrent#config#get('syntax_nested_braces') -> g:rtorrent#syntax_nested_braces

function! rtorrent#config#get(key) abort                                 "{{{
  if exists('b:rtorrent_{a:key}')
    return get(b:, $'rtorrent_{a:key}')
  elseif exists('g:rtorrent_{a:key}')
    return get(g:, $'rtorrent_{a:key}')
  else
    return get(g:, $'rtorrent#{a:key}')
  endif
endfunction "}}}

function! rtorrent#config#syntax_values() abort                          "{{{
  return #{
      \ S: rtorrent#config#get('syntax_nested_strings'),
      \ C: rtorrent#config#get('syntax_nested_braces'),
      \ P: rtorrent#config#get('syntax_nested_parens'),
      \ D: rtorrent#config#get('syntax_nested_dparens'),
      \ F: rtorrent#config#get('syntax_nested_flist'),
      \}
endfunction "}}}

