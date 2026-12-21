" ==============================================================================
" ~/vim-rtorrent-syntax/autoload/rtorrent/fold.vim
" First Created: 17 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================
scriptencoding utf-8

function! rtorrent#fold#text() abort                                     "{{{
  let wwidth = winwidth('.')

  let title = getline(v:foldstart, min([v:foldstart+5, v:foldend]))
        \ ->map({_,s -> substitute(s, '^#\?\s*\(.\{-}\)\s*\\\?$', '\1', '')})
        \ ->join(' ')

  " start with name of the first command in the fold
  let title = substitute(title, '^\%(\|((\|{(\|(\)\s*\(\h\k*\)\s*[,=]\?\s*', '\1 ~ ', '')

  if len(title) > wwidth - 30
    let title = title[:wwidth - 30] .. '...'
  endif

  let foldsize = v:foldend - v:foldstart + 1

  let linecount = printf('%5s lines]', '[' .. foldsize)

  let remaining = wwidth - v:foldlevel - strdisplaywidth(linecount) - strdisplaywidth(title) - 10
  return $'+{repeat('-', v:foldlevel - 1)} {title} {repeat(' ', remaining)}{linecount}'
endfunction "}}}
