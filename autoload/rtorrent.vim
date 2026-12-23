scriptencoding utf-8

function! s:define(name, default) abort                                  "{{{
  let g:{a:name} = get(g:, a:name, a:default)
endfunction"}}}
" Variables                                                               {{{1

" syntax highlight: nesting groups                                        {{{
call s:define('rtorrent#syntax_nested_strings', 3)
call s:define('rtorrent#syntax_nested_braces',  2)
call s:define('rtorrent#syntax_nested_parens',  4)
call s:define('rtorrent#syntax_nested_dparens', 3)
call s:define('rtorrent#syntax_nested_flist',   2)

" enable folding?
call s:define('rtorrent#syntax_nested_folding_enable', 'S[12]\|P[123]\|D[12]\|F[12]')
"}}}

" syntax highlight: colors for nested groups                              {{{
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
"}}}

call s:define('rtorrent#methodlist_file', v:null)
"}}}1

" State:
function! rtorrent#_get_state() abort                                    "{{{
  return s:st
endfunction "}}}
function! rtorrent#init_syn_state() abort                                "{{{
  let s:st['nested'] = rtorrent#config#syntax_values()
  return s:st
endfunction "}}}

"{{{ initial s:st
if !exists('s:st')
  let s:st = #{
        \ cmd_defs: {},
        \ cmd_default: {},
        \ arg_types: {},
        \ args_cache: {},
        \ args_names: {},
        \ args_name2val: {},
        \ nested_groups: '',
        \ nested_groups_string_only: '',
        \ }
endif
"}}}
function! s:st.method_names() abort                                      "{{{
  if empty(get(self, 'known_method_names'))
    call rtorrent#methods#import_methodlist()
  endif
  return self.known_method_names
endfunction "}}}
function! s:st.lookupSynCache(name) abort                                "{{{
  " name is with prefix
  let res = get(self.args_cache, a:name)
  return empty(res) ? #{found: v:false, name: a:name} :
        \ #{name: a:name, found: v:true}->extend(res)
endfunction "}}}
function! s:st.lookupArgCache(ctx, val) abort                            "{{{
  let key  = json_encode(a:val)
  let name = get(self.args_names, key)
  if !empty(name)
    return self.lookupSynCache(a:ctx .. name)
  else
    " Construct new, distinct unique name
    let name = 'Args' .. len(a:val)
    if !empty(a:val)
      if get(a:val[0], 'repeat')
        let name ..= 'Repeat'
      endif
      let name ..= substitute(get(a:val[0], 'type', 'any'), '\%(^\|[^[:alnum:]]\+\)\([[:alnum:]]*\)', '\u\1', 'g')
    endif
    let suf = ''
    while exists('self.args_name2val[name .. suf]')
      let suf = '_' .. (suf[1:] + 1)
    endwhile
    let name = name .. suf

    let self.args_names[key] = name
    let self.args_name2val[name] = a:val

    return #{name: a:ctx .. name, ctx: a:ctx, found: v:false}
  endif
endfunction "}}}
function! s:st.putArgCache(name, script, needed) abort                   "{{{
  let self.args_cache[a:name] = #{script: a:script, needed: a:needed}
endfunction "}}}
function! s:st.commands() abort                                          "{{{
  return [self.cmd_default] + self.cmd_defs->values()
endfunction "}}}

" Syntax nesting helpers

function! s:nested_keys(except = '^$') abort                             "{{{
  return rtorrent#config#syntax_values()->keys()->filter({_, x -> x =~# a:except ? v:false : v:true})
endfunction "}}}

function! rtorrent#nestrange(key=v:none, S=v:true) abort                 "{{{
  let nested = rtorrent#config#syntax_values()
  let res = []
  for S in a:S ? range(1, nested.S) : [1]
    let res += [#{S: S}]
    if a:key ==# 'S'
      continue
    endif
    for k in type(a:key) == v:t_none ? s:nested_keys('S') : flatten([a:key])
      for v in range(2, nested[k])
        let res += [{'S': S, k: v}]
      endfor
    endfor
  endfor
  return res
endfunction "}}}

function! rtorrent#nested(nest, group = '') abort                        "{{{
  let nested = rtorrent#config#syntax_values()
  let str = 'S' .. min([get(a:nest, 'S', 1), nested.S])
  for k in s:nested_keys('S')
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

function! rtorrent#nested_template(nest, xs) abort                       "{{{
  let str = rtorrent#nested(a:nest)[8:]
  return a:xs->map({_, x -> substitute(x, '{NEST}', str, 'g')})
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

  let lst = type(a:xs) == v:t_list ? a:xs->copy() : [a:xs]
  call map(lst, { _, v ->
        "\ huh
        \ (v =~# '{NEST}') ? substitute(v, '{NEST}', prefix[8:], '') :
        "\ huh
        \ (!empty(key) && v ==# $'rtorrentP{key}') ? substitute(v, 'rtorrent', prefix, '') :
        "\ huh
        \ (v =~# $'^@\?rtorrent\%({s:st.nested_groups_string_only}\)\%(List\)\?$')
        \ ? substitute(v, 'rtorrent', prefixS, '') :
        \ (v =~# $'^@\?rtorrent\%({s:st.nested_groups}\)\%(List\)\?$')
        \ ? substitute(v, 'rtorrent', prefix, '') :
        \ v })
  return lst
endfunction "}}}

function! rtorrent#hldefine(prefix, hllist, limit, def=v:none) abort     "{{{
  " Rotate nested delimiter colors
  if len(a:hllist) <= 1 && empty(a:def)
    return
  endif
  for i in range(1, a:limit)
    if i > len(a:hllist) || empty(a:hllist[i-1])
      let newhl = !empty(a:def) ? a:def(i) : #{linksto: a:prefix .. i % len(a:hllist) + 1}
    else
      let newhl = a:hllist[i - 1]
    endif
    call hlset([#{name: a:prefix .. i}->extend(newhl)])
  endfor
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
