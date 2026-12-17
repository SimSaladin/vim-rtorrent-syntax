" ==============================================================================
" ~/vim-rtorrent-syntax/autoload/rtorrent/format.vim
" Description: a
" First Created: 17 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================
scriptencoding utf-8

let s:indent_syntax_groups = join([
      \ 'rtorrentStatement',
      \ 'rtorrentS\d\+[A-Z0-9]*P[CPDF]',
      \ 'rtorrentS\d\+[A-Z0-9]*String',
      \ 'rtorrentS\d\+[A-Z0-9]*StringEval',
      \], '\|')

" script-local names
let s:getSynStack = function('rtorrent#format#_getSynStack')

function! rtorrent#format#_getSynStack(line = '.', col = '.') abort      "{{{
  let line  = type(a:line) == v:t_number ? a:line : line(a:line)
  let col   = type(a:col) == v:t_number ? a:col : a:col ==# '.' ? col(a:col) : col([line, a:col])
  let stack = map(synstack(line, col), {_, x -> synIDattr(x, 'name')})
  call filter(stack, {_, x -> x =~# '^\%('..s:indent_syntax_groups..'\)$'})
  return stack
endfunction"}}}

function! rtorrent#format#indentexpr(line = v:lnum) abort                "{{{
  " Reset to 0 if previous line didn't end with line continuation.
  if a:line <= 1 || getline(a:line - 1) !~# '\%(\_^\|[^\\]\%(\\\\\)*\)\\$'
    return 0
  endif
  let stackEnd = s:getSynStack(a:line - 1, '$')
  " Reset to 0 if we are not in the middle of an RC statement.
  if empty(stackEnd)
    return 0
  endif
  let ind = indent(a:line - 1)
  " Always increase indent of the first continued line, because the
  " statement we are continuing began in first column.
  if ind == 0
    return shiftwidth()
  endif
  " Increase indent by the previous line's nesting difference
  let stack0 = s:getSynStack(a:line - 1, 1)
  let ind += (stackEnd->len() - stack0->len()) * shiftwidth()
  " Add to indent current line's nesting difference, if it seems it would
  " decrease the indent level
  if getline(a:line) =~# '^\s*[)}]'
    let stack0 = s:getSynStack(a:line, 1)
    let stackEnd = s:getSynStack(a:line, '$')
    let ind += (stackEnd->len() - stack0->len()) * shiftwidth()
  endif
  return max([shiftwidth(), ind])
endfunction"}}}

function! rtorrent#format#expr() abort                                   "{{{
  " TODO does not do anything interesting yet
  if mode() =~# '[iR]'
    return -1
  endif

  " Temporarily disable folds and save view
  let saveview = winsaveview()
  let foldenable = &l:foldenable
  setlocal nofoldenable

  let top = v:lnum
  let bottom = v:lnum
  let lines_old = getline(top, bottom)
  let tries = 0 " TODO
  let textwidth = &l:textwidth == 0 ? 79 : &l:textwidth

  "while tries > 0
  "  " Format the range of lines...
  "  "silent! execute printf('normal! %sG=%sG', top+1, bottom)
  "endwhile


  " Restore fold & view
  let &l:foldenable = foldenable
  call winrestview(saveview)

  " Set cursor
  execute 'normal!' bottom .. 'G^'

  if tries == 0
    silent! undo
    throw 'Formatting of selected text failed!'
  endif
endfunction "}}}
