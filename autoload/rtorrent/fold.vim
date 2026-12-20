" ==============================================================================
" ~/vim-rtorrent-syntax/autoload/rtorrent/fold.vim
" First Created: 17 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================
scriptencoding utf-8

function! rtorrent#fold#text() abort "{{{
  let title = getline(v:foldstart, min([v:foldstart+5, v:foldend]))
        \ ->map({_,s -> substitute(s, '^\s*\(.\{-}\)\s*\\\?$', '\1', '')})
        \ ->join(' ')
  if len(title) > 70
    let title = title[:min([&textwidth, 70])] .. '...'
  endif
  let foldsize = v:foldend - v:foldstart + 1
  let linecount = foldsize .. ' lines'
  return '+' .. repeat('-', v:foldlevel - 1) .. ' ' .. linecount .. ': ' .. title
endfunction "}}}
