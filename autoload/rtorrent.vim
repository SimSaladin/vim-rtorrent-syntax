scriptencoding utf-8

" State

"{{{ initial s:st
let s:st = #{
      \ cmd_defs: {},
      \ cmd_default: {},
      \ arg_types: {},
      \ args_cache: {},
      \ nested_groups: '',
      \ nested_groups_string_only: '',
      \ }
"}}}

function! rtorrent#_get_state() abort                                    "{{{
  return s:st
endfunction "}}}

function! rtorrent#init_syn_state() abort                                "{{{
  let new = s:st->copy()
  let new['args_cache'] = {}
  let new['nested'] = rtorrent#GetConfigNested()
  let s:st = new
  return s:st
endfunction "}}}

function! s:st.method_names() abort                                      "{{{
  if empty(get(self, 'known_method_names'))
    call rtorrent#methods#import_methodlist()
  endif
  return self.known_method_names
endfunction "}}}

function! s:st.lookupArgCache(ctx, val) abort                            "{{{
  for [i, x] in items(get(self.args_cache, a:ctx, []))
    let [v, n] = x
    if v ==# a:val
      return n
    endif
  endfor
  return v:none
endfunction "}}}

function! s:st.putArgCache(ctx, val) abort                               "{{{
  if !exists('self.args_cache[a:ctx]')
    let self.args_cache[a:ctx] = []
  endif
  let name = $'{a:ctx}Args{self.args_cache[a:ctx]->len() + 1}'
  let self.args_cache[a:ctx] += [[a:val, name]]
  return name
endfunction "}}}

function! s:st.commands() abort                                          "{{{
  return [self.cmd_default] + self.cmd_defs->values()
endfunction "}}}

" Configuration mgmt

function! s:define(name, default) abort                                  "{{{
  let g:{a:name} = get(g:, a:name, a:default)
endfunction"}}}

" Variables (defaults)                                                    {{{1
call s:define('rtorrent#syntax_nested_strings', 3)
call s:define('rtorrent#syntax_nested_braces',  2)
call s:define('rtorrent#syntax_nested_parens',  4)
call s:define('rtorrent#syntax_nested_dparens', 3)
call s:define('rtorrent#syntax_nested_flist',   2)

call s:define('rtorrent#methodlist_file', v:null)

call s:define('rtorrent#syntax_strings_highlight', [
      \ #{linksto: 'String'},
      \ #{linksto: 'Underlined'},
      \ #{ctermfg: '5',   guifg: '#d33682', cterm: #{italic: 1}},
      \])

call s:define('rtorrent#syntax_strings_highlight_unquoted', [])

call s:define('rtorrent#syntax_strings_highlight_delim', [
      \ v:null,
      \ #{ctermfg: '13',  guifg: '#6c71c4', cterm: #{italic: 1}, gui: #{italic: 1}},
      \ #{ctermfg: '5',   guifg: '#d33682', cterm: #{undercurl: 1}},
      \])

call s:define('rtorrent#syntax_strings_highlight_charesc', [
      \ v:null,
      \])

call s:define('rtorrent#syntax_nested_braces_hl',  [
      \ #{ctermfg: '135', guifg: '#71A100', gui: #{bold: 1}, cterm: #{bold: 1}},
      \ #{ctermfg: '133', guifg: '#437E00', gui: #{bold: 1}, cterm: #{bold: 1}},
      \])
call s:define('rtorrent#syntax_nested_parens_hl',  [
      \ #{ctermfg: '167', guifg: '#E61052'},
      \ #{ctermfg: '4',   guifg: '#B86B00', gui: #{bold: 1}, cterm: #{bold: 1}},
      \ #{ctermfg: '165', guifg: '#4544C9', gui: #{bold: 1}, cterm: #{bold: 1}},
      \ #{ctermfg: '5',   guifg: '#B87E00', gui: #{bold: 1}, cterm: #{bold: 1}},
      \])
call s:define('rtorrent#syntax_nested_dparens_hl', [
      \ #{ctermfg: '5',   guifg: '#B87E00', gui: #{bold: 1}, cterm: #{bold: 1}},
      \ #{ctermfg: '165', guifg: '#C82410', gui: #{bold: 1}, cterm: #{bold: 1}},
      \ #{ctermfg: '133', guifg: '#437E00', gui: #{bold: 1}, cterm: #{bold: 1}},
      \ #{ctermfg: '160', guifg: '#C21039'},
      \])
call s:define('rtorrent#syntax_nested_flist_hl',   [
      \ #{ctermfg: '167', guifg: '#9600D6', gui: #{bold: 1}, cterm: #{bold: 1}},
      \ #{ctermfg: '162', guifg: '#82357E', gui: #{bold: 1}, cterm: #{bold: 1}},
      \])
"}}}1

" Syntax nesting helpers

function! rtorrent#hldefine(prefix, defs, limit, auto=v:none) abort                        "{{{
  " Rotate nested delimiter colors
  if len(a:defs) <= 1 && empty(a:auto)
    return
  endif
  for i in range(1, a:limit)
    if i > len(a:defs) || empty(a:defs[i - 1])
      let def = empty(a:auto) ? #{linksto: a:prefix .. i % len(a:defs) + 1} : a:auto(i)
    else
      let def = a:defs[i - 1]
    endif
    call hlset([#{name: a:prefix .. i}->extend(def)])
  endfor
endfunction "}}}

function! rtorrent#GetConfigNested() abort                               "{{{
  return #{
      \ S: g:rtorrent#syntax_nested_strings,
      \ C: g:rtorrent#syntax_nested_braces,
      \ P: g:rtorrent#syntax_nested_parens,
      \ D: g:rtorrent#syntax_nested_dparens,
      \ F: g:rtorrent#syntax_nested_flist,
      \}
endfunction "}}}

function! rtorrent#NestedSyntaxKeys(except = '^$') abort                 "{{{
  let ks = rtorrent#GetConfigNested()->keys()
  call filter(ks, {_, x -> x =~# a:except ? v:false : v:true})
  return ks
endfunction "}}}

function! rtorrent#nestrange(key=v:none, S=v:true) abort                 "{{{
  let nested = rtorrent#GetConfigNested()
  let res = []
  for S in a:S ? range(1, nested.S) : [1]
    let res += [#{S: S}]
    if a:key ==# 'S'
      continue
    endif
    for k in type(a:key) == v:t_none ? rtorrent#NestedSyntaxKeys('S') : flatten([a:key])
      for v in range(2, nested[k])
        let res += [{'S': S, k: v}]
      endfor
    endfor
  endfor
  return res
endfunction "}}}

function! rtorrent#nested(nest, group = '') abort                        "{{{
  let nested = rtorrent#GetConfigNested()
  let str = 'S' .. min([get(a:nest, 'S', 1), nested.S])
  for k in rtorrent#NestedSyntaxKeys('S')
    let lvl = (get(a:nest, k, 1) - 1) % nested[k] + 1
    if lvl > 1
      let str ..= k .. lvl
    endif
  endfor
  if a:group =~# '{NEST}'
      return substitute(a:group, '{NEST}', str, '')
  else
    return 'rtorrent' .. str .. substitute(a:group, '^rtorrent', '', '')
  endif
endfunction "}}}

function! rtorrent#nested_template(nest, xs) abort                        "{{{
  let str = rtorrent#nested(a:nest)[8:]
  return a:xs->map({_, x -> substitute(x, '{NEST}', str, 'g')})
endfunction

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

  let lst = type(a:xs) == v:t_list ? a:xs->copy() : [a:xs]
  call map(lst, { _, v ->
        \ (v =~# '{NEST}')
        \ ? substitute(v, '{NEST}', prefix[8:], '') :
        \ (!empty(key) && v ==# $'rtorrentP{key}') ? substitute(v, 'rtorrent', prefix, '') :
        \ (v =~# $'^@\?rtorrent\%({s:st.nested_groups_string_only}\)\%(List\)\?$')
        \ ? substitute(v, 'rtorrent', prefixS, '') :
        \ (v =~# $'^@\?rtorrent\%({s:st.nested_groups}\)\%(List\)\?$')
        \ ? substitute(v, 'rtorrent', prefix, '') :
        \ v })
  return lst
endfunction "}}}

" Completion

function! rtorrent#omnifunc(findstart, base) abort                       "{{{
  if a:findstart
    " locate the start of the word
    let line = getline('.')
    let start = col('.') - 1
    while start > 0 && line[start - 1] =~ '\k'
      let start -= 1
    endwhile
    return start
  else
    " find match matching with "a:base"
    let res = []
    for m in s:st.method_names()
      if m =~ '^' .. a:base
        let cdef = get(s:st.cmd_defs, m)
        if !empty(cdef)
          let args = join(cdef.args->copy()->map({_,x -> x.type .. (get(x,'repeat') ? '(*)' : '')}), ', ')
          call add(res, #{
                \ word: a:base =~# '^$' ? (m .. '=') : ('(' .. m .. ')'),
                \ abbr: m,
                \ menu: args,
                \ info: $'{m} = {args}' .. "\n\n" .. $'(group: {get(cdef, 'group', '(n/a)')})',
                \ kind: 'm',
                \})
        else
          call add(res, m)
        endif
      endif
    endfor
    return res
  endif
endfunction "}}}

" Generic helpers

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
