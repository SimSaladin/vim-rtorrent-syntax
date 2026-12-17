scriptencoding utf-8

if !exists('s:st')
  let s:st = #{cmds:[], args_cache:{}, cmd_defs:[], known_method_names:[]}
endif

" Groups that have variants for different nested levels, e.g. rtorrentCommand -> rtorrentS1Command
let s:nested_groups             = 'Command\|CommandComma\|DollarCommand'
let s:nested_string_only_groups = 'P[PDFC]\|BareString\|EscapeChar\|String\|StringEval'

function! rtorrent#init_syn_state() abort                                "{{{
  let new = s:st->copy()
  let new['args_cache'] = {}
  let new['nested'] = rtorrent#GetConfigNested()
  let s:st = new
  return new
endfunction "}}}

function! rtorrent#GetConfigNested() abort                               "{{{
  return #{
      \ C: get(g:, 'rtorrent_syntax_nested_braces', 2),
      \ D: get(g:, 'rtorrent_syntax_nested_dparens', 3),
      \ F: get(g:, 'rtorrent_syntax_nested_flist', 2),
      \ P: get(g:, 'rtorrent_syntax_nested_parens', 4),
      \ S: get(g:, 'rtorrent_syntax_nested_strings', 3),
      \}
endfunction "}}}

function! rtorrent#GetConfigCommands() abort                             "{{{
  return get(g:, 'rtorrent_syntax_commands', {})
endfunction "}}}

function! rtorrent#NestedSyntaxKeys(except = '^$') abort                 "{{{
  let ks = rtorrent#GetConfigNested()->keys()
  call filter(ks, {_, x -> x =~# a:except ? v:false : v:true})
  return ks
endfunction "}}}

function! rtorrent#GetProp(self, obj, key, def) abort                    "{{{
  let X = get(a:obj, a:key, a:def)
  if type(X) == v:t_func
    return call(X, [a:obj, a:self])
  elseif type(a:def) == v:t_list
      return type(X) == v:t_list ? X : type(X) == v:t_none ? [] : [X]
  else
    return X
  endif
endfunction "}}}

function! rtorrent#nestrange(key=v:none, S=v:true, fixed={}) abort       "{{{
  let nested = rtorrent#GetConfigNested()
  let res = []
  for S in a:S ? range(1, nested.S) : [get(fixed, 'S', 1)]
    let res += [#{S: S}]
    for k in type(a:key) == v:t_none ? rtorrent#NestedSyntaxKeys('^S$') : flatten([a:key])
      for v in range(2, nested[k])
        let res += [{'S': S, k: v}]
      endfor
    endfor
  endfor
  return res
endfunction "}}}

function! rtorrent#nested(nest, group = '') abort                        "{{{
  let nested = rtorrent#GetConfigNested()
  let group = 'rtorrentS' .. min([get(a:nest, 'S', 1), nested.S])
  for k in rtorrent#NestedSyntaxKeys('^S$')
    let lvl = (get(a:nest, k, 1) - 1) % nested[k] + 1
    if lvl > 1
      let group ..= k .. lvl
    endif
  endfor
  return group .. substitute(a:group, '^rtorrent\%(S\d\+\)\?', '', '')
endfunction "}}}

function! rtorrent#nestedGroups(nest, xs) abort                          "{{{
  let prefix  = rtorrent#nested(a:nest)
  let prefixS = rtorrent#nested(#{S: get(a:nest, 'S', 1)})

  let key = v:none
  let val = v:none
  for [k, v] in a:nest->items()
    if k !=# 'S' && v > 1
      let key = k
      let val = v
      break
    endif
  endfor

  return map((type(a:xs) == v:t_list ? a:xs->copy() : [a:xs]), { _, v ->
        \ (!empty(key) && v ==# ('rtorrentP'..key)) ? substitute(v, '^rtorrent', prefix, '') :
        \ (v =~# '^rtorrent\%(' .. s:nested_string_only_groups .. '\)$') ? substitute(v, '^rtorrent', prefixS, '') :
        \ (v =~# '^rtorrent\%(' .. s:nested_groups .. '\)$') ? substitute(v, '^rtorrent', prefix, '') :
        \ v })
endfunction "}}}

function! rtorrent#get_syn_stack(line = '.', col = '.') abort            "{{{
  let line  = type(a:line) == v:t_number ? a:line : line(a:line)
  let col   = type(a:col) == v:t_number ? a:col : a:col ==# '.' ? col(a:col) : col([line, a:col])
  let stack = map(synstack(line, col), {_, x -> synIDattr(x, 'name')})
  call filter(stack, {_, x -> x =~# '^rtorrent\%(Statement\|S\d\+.*P[CPDF]\)$'})
  return stack
endfunction"}}}

function! rtorrent#indent(line = v:lnum) abort                           "{{{
  " Reset to 0 if previous line didn't end with line continuation.
  if a:line <= 1 || getline(a:line - 1) !~# '\%(\_^\|[^\\]\%(\\\\\)*\)\\$'
    return 0
  endif

  let stackEnd = rtorrent#get_syn_stack(a:line - 1, '$')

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
  let stack0 = rtorrent#get_syn_stack(a:line - 1, 1)
  let ind += (stackEnd->len() - stack0->len()) * shiftwidth()

  " Add to indent current line's nesting difference, if it seems it would
  " decrease the indent level
  if getline(a:line) =~# '^\s*[)}]'
    let stack0 = rtorrent#get_syn_stack(a:line, 1)
    let stackEnd = rtorrent#get_syn_stack(a:line, '$')
    let ind += (stackEnd->len() - stack0->len()) * shiftwidth()
  endif

  return max([shiftwidth(), ind])
endfunction"}}}

function! rtorrent#_get_state() abort                                    "{{{
  return s:st
endfunction "}}}

function! rtorrent#declareCmd(id, opts) abort                            "{{{
  let x = type(a:opts) == v:t_list ? #{args: a:opts} : a:opts
  if !exists('x.id')
    let x['id'] = a:id
  endif
  if !exists('x.pattern')
    let x['pattern'] = a:id
  endif
  let s:st.cmd_defs += [x]
endfunction "}}}

function! rtorrent#declareCmds(common, commands) abort                   "{{{
  for [k, v] in items(a:commands)
    let x = a:common->copy()
    if type(v) == v:t_dict
      call extend(x, v)
    elseif type(v) == v:t_list
      let x['args'] = v
    endif
    call rtorrent#declareCmd(k, x)
  endfor
endfunction "}}}

function! rtorrent#lookupArgCache(ctx, val) abort                        "{{{
  for [i, x] in items(get(s:st.args_cache, a:ctx, []))
    let [v, n] = x
    if v ==# a:val
      return n
    endif
  endfor
  return v:none
endfunction "}}}

function! rtorrent#putArgCache(ctx, val) abort                           "{{{
  if !exists('s:st.args_cache[a:ctx]')
    let s:st.args_cache[a:ctx] = []
  endif
  let name = a:ctx .. 'Args' .. (s:st.args_cache[a:ctx]->len() + 1)
  let s:st.args_cache[a:ctx] += [[a:val, name]]
  return name
endfunction "}}}
