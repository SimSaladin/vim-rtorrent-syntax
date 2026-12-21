" ==============================================================================
" First Created: 17 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================
scriptencoding utf-8

let s:st = rtorrent#_get_state()

" Method arguments info for syntax etc.
function! s:type(id, contains, repeat=v:false) abort                     "{{{
  let s:st.arg_types[a:id] = #{contains: a:contains, repeat: a:repeat}
endfunction "}}}

function! s:validateMethodArg(x) abort                                   "{{{
  let x = type(a:x) == v:t_dict ? a:x : #{type: a:x}
  let type = get(x, 'type', 'default')
  let x['type'] = type
  let x['contains'] = get(x, 'contains', [])
  for t in split(type, '|')
    let c = get(s:st.arg_types, t)
    if empty(c)
      throw $'Error: no type configuration for type: {t}'
    endif
    let x['contains'] += get(c, 'contains', [])
    if !exists('x.repeat')
      let x['repeat'] = get(c, 'repeat')
    endif
  endfor
  call uniq(x['contains']->sort())
  return x
endfunction "}}}

function! rtorrent#methods#add(id, opts) abort                           "{{{
  let base = type(a:opts) == v:t_list ? #{args: a:opts} : a:opts
  call map(base.args, {_, x -> s:validateMethodArg(x) })
  for id in a:id =~ '{' ? expand(a:id, 1, 1) : [a:id]
    let x = base->copy()
    let x['id'] = id
    if !exists('x.pattern')
      let x['pattern'] = id
    endif
    if id ==# '_'
      let s:st.cmd_default = x
    else
      let s:st.cmd_defs[id] = x
    endif
  endfor
endfunction "}}}

function! rtorrent#methods#add_all(commands, common={}) abort            "{{{
  for [k, v] in items(a:commands)
    let x = a:common->copy()
    if type(v) == v:t_dict
      call extend(x, v)
    elseif type(v) == v:t_list
      let x['args'] = v
    endif
    call rtorrent#methods#add(k, x)
  endfor
endfunction "}}}

function! rtorrent#methods#load() abort                                  "{{{
  call rtorrent#methods#import_methodlist()
  return v:true
endfunction "}}}

function! rtorrent#methods#import_methodlist(file=v:none) abort          "{{{
  let file = empty(a:file) ? g:rtorrent#methodlist_file : a:file
  if empty(file)
    let file = globpath(&runtimepath, 'data/rtorrent/methodlist.txt')
  endif
  if empty(file)
    throw 'Could not locate method list file in rtp! data/rtorrent/methodlist.txt!'
  endif
  let lines = readfile(expand(file))
  let s:st['known_method_names'] = lines
  return v:true
endfunction "}}}

function! rtorrent#methods#type(id, contains, repeat=v:none) abort       "{{{
  call s:type(a:id, a:contains, a:repeat)
endfunction "}}}

" Default argument type definitions                                       {{{1
" List of syntax groups for an argument when no command-specific config exists.
call s:type('default',  ['rtorrentContinue', '@rtorrentLiteral', 'rtorrentString'])
call s:type('value',    ['rtorrentNumber'])
call s:type('boolean',  ['rtorrentBool'])
call s:type('number',   ['rtorrentNumber'])
call s:type('interval', ['rtorrentInterval'])
call s:type('time',     ['rtorrentTime'])
" stringy argument; may or may not have begin/end delimiters ('"..."').
call s:type('string',   ['rtorrentString', 'rtorrentStringBare'])
call s:type('strings',  ['rtorrentString', 'rtorrentStringBare'], v:true)
" stringy command (method call)
call s:type('cmd',      ['rtorrentStringEval', '@rtorrentCommandEqList'])
call s:type('cmds',     ['rtorrentStringEval', '@rtorrentCommandEqList'], v:true)
" method name as argument to e.g. method.insert
call s:type('method_name', ['rtorrentMethodNameArg'])
" method type, e.g. method.insert
call s:type('method_type', ['rtorrentType', 'rtorrentTypeDelimiter'])
" String argument that is a keyboard key reference, e.g. "&", "^G", "0123", "...", etc.
call s:type('bind_key',    ['rtorrentCtrlChar', 'rtorrentOctalKey', 'rtorrentEscapeChar', 'rtorrentStringKey'])

" Default method definitions                                              {{{1

" catch-all default
call rtorrent#methods#add('_',
      \ #{pattern: '\h\k*', regex: v:true, args: [#{repeat: v:true}]})

call rtorrent#methods#add_all({
      \ 'print':    [#{type: 'string', repeat: v:true}],
      \ 'cat':      [#{type: 'string', repeat: v:true}],
      \ 'value':    ['string|value', 'value'],
      \ 'try':      ['cmd'],
      \ 'catch':    ['cmd'],
      \ 'if':       ['value', 'default', 'default'],
      \ 'branch':   ['cmd', 'cmd', 'cmd'],
      \ 'not':      ['boolean'],
      \ 'false':    [],
      \ '{and,or}': [#{type: 'boolean', repeat: v:true}],
      \ 'do':       ['cmds'],
      \ 'schedule': ['string', 'time|number', 'interval|number', 'cmd' ],
      \ '{less,greater,equal}':  ['cmd', 'cmd'],
      \ 'compare':  ['string', 'cmds'],
      \ })

call rtorrent#methods#add('argument.{0,1,2,3,4}', #{
      \ args: [],
      \ group: 'Argument',
      \ })

call rtorrent#methods#add('math.{add,sub,mul,div,mod,min,max,cnt,avg,med}', #{
      \  args: [#{repeat: v:true, type: 'string|value'}],
      \ })

call rtorrent#methods#add('d.{hash,name,base_path,base_filename,load_date}', ['string'])
call rtorrent#methods#add('d.multicall2', ['string', 'cmds'])
call rtorrent#methods#add('f.multicall', ['string', 'string', 'cmds'])
call rtorrent#methods#add('p.multicall', ['string', 'cmds'])
call rtorrent#methods#add('t.multicall', ['string', 'cmds'])
call rtorrent#methods#add_all({
      \ 'execute.{throw,nothrow,capture,capture_nothrow}{,.bg}': [#{repeat: v:true, type: 'string'}],
      \ 'lua.execute{,.str}': ['string'],
      \})
call rtorrent#methods#add_all({
      \ 'method.insert':        ['method_name', 'method_type', 'value|cmd'],
      \ 'method.insert.value':  ['method_name', 'value'],
      \ 'method.insert.bool':   ['method_name', 'boolean'],
      \ 'method.insert.string': ['method_name', 'string'],
      \ 'method.insert.{simple,c_simple,s_c_simple}': ['method_name', 'cmd'],
      \ 'method.get':           ['method_name'],
      \ 'method.set':           ['method_name', 'cmd'],
      \ 'method.has_key':       ['method_name', 'string'],
      \ 'method.set_key':       ['method_name', 'string', 'cmd'],
      \ 'method.list_keys':     ['method_name'],
      \ 'method.redirect':      ['method_name', 'method_name'],
      \ 'method.erase':         ['method_name'],
      \ })
call rtorrent#methods#add('view.filter', ['string', 'cmds'])
call rtorrent#methods#add('view.sort', ['string', 'value'])
call rtorrent#methods#add('view.sort_{new,current}', ['string', 'cmds'])

" pyro.* (rtorrent-ps/pyroscpe only)
call rtorrent#methods#add('pyro.bind_key', ['string', 'bind_key', 'cmd'])

" string functions
" https://github.com/rakshasa/rtorrent/blob/master/doc/manual/string_functions.md
call rtorrent#methods#add('string.length', ['string'])
call rtorrent#methods#add('string.equals', ['string', 'strings'])
call rtorrent#methods#add('string.{starts_with,ends_with}', ['string', 'strings'])
call rtorrent#methods#add('string.{contains,contains_i}', ['string', 'strings'])
call rtorrent#methods#add('string.substr', ['string', 'value','value','string'])
call rtorrent#methods#add('string.split', ['string', 'string'])
call rtorrent#methods#add('string.join', ['string', 'default'])
call rtorrent#methods#add('string.{lpad,rpad}', ['string', 'value','value'])
call rtorrent#methods#add('string.{strip,lstrip,rstrip}', ['string', 'strings'])
call rtorrent#methods#add('string.{map,replace}', ['string', 'default']) " XXX: {old, new}, ...
