scriptencoding utf-8

function! rtorrent#get_syn_stack(line = '.', col = '.') abort
  let line = type(a:line) == v:t_number ? a:line : line(a:line)
  let col = type(a:col) == v:t_number ? a:col :
        \ a:col ==# '.' ? col(a:col) : col([line, a:col])
  let stack = map(synstack(line, col), {_, x -> synIDattr(x, 'name')})
  call filter(stack, {_, x -> x =~# '^rtorrent\%(Statement\|[BP][DF]\?\d*\)$'})
  return stack
endfunction

function! rtorrent#indent(line = v:lnum) abort
  " Reset to 0 if previous line didn't end with line continuation.
  if a:line <= 1 || getline(a:line - 1) !~# '\\\s*$'
    return 0
  endif

  let stackEnd = rtorrent#get_syn_stack(a:line - 1, '$')

  " Reset to 0 if we are not in the middle of an RC statement.
  if empty(stackEnd)
    return 0
  endif

  let indent = indent(a:line - 1)

  " Always increase indent of the first continued line, because the
  " statement we are continuing began in first column.
  if indent == 0
    return &l:shiftwidth
  endif

  " Increase indent by the previous line's nesting difference
  let stack0 = rtorrent#get_syn_stack(a:line - 1, 1)
  let indent += (stackEnd->len() - stack0->len()) * &l:shiftwidth

  " Add to indent current line's nesting difference, if it seems it would
  " decrease the indent level
  if getline(a:line) =~# '^\s*[)}]'
    let stack0 = rtorrent#get_syn_stack(a:line, 1)
    let stackEnd = rtorrent#get_syn_stack(a:line, '$')
    let indent += (stackEnd->len() - stack0->len()) * &l:shiftwidth
  endif

  return max([&l:shiftwidth, indent])
endfunction
