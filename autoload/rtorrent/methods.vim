" ==============================================================================
" First Created: 17 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================
scriptencoding utf-8

function! rtorrent#methods#add(id, opts, defaults=s:common) abort        "{{{
  " Add a single method specification.
  " id: the method name or an unique id (specify) opts.pattern instead.
  " opts: dict:
  "   id : str
  "   pattern : str
  "   args : list[method_arg_spec]
  "   regex : bool - is pattern a regex (default keyword)
  " Arguments:
  "   object with keys [type OR contains, repeat bool]
  let base = empty(a:defaults) ? {} : copy(a:defaults)
  call extend(base, type(a:opts) == v:t_list ? #{args: a:opts} : a:opts)
  let base['pattern'] = get(base, 'pattern', a:id)
  " validate arguments list
  call map(base.args, {_, x -> s:validateMethodArg(x)})
  " treat the pattern (id) as wildcard if it appears so and regex is not
  " defined. Expand it and add every possible name separately.
  if !get(base, 'regex') && base.pattern =~# '{'
    for name in expand(base.pattern, 1, 1)
      let s:st.cmd_defs[name] = base->copy()->extend(#{pattern: name, id: name, _origId: a:id})
    endfor
  elseif a:id ==# '_'
    let s:st.cmd_default = base
  else
    let s:st.cmd_defs[a:id] = base
  endif
endfunction "}}}

function! rtorrent#methods#add_all(commands, common={}) abort            "{{{
  " Methods: add a bunch of methods given as a dict.
  for [k, v] in items(a:commands)
    call rtorrent#methods#add(k, a:common->copy()->extend(type(v) == v:t_dict ? v : #{args: v}))
  endfor
endfunction "}}}

function! rtorrent#methods#type(id, contains, repeat=v:none) abort       "{{{
  " Define methods for the config.
  " Type: Method arguments info for syntax etc.
  call s:type(a:id, a:contains, {}, a:repeat)
endfunction "}}}

function! rtorrent#methods#load() abort                                  "{{{
  " Load configured methods for use.
  call rtorrent#methods#import_methodlist()
  return v:true
endfunction "}}}

function! rtorrent#methods#import_methodlist(file=v:none) abort          "{{{
  " Import method list (see: system.listMethods).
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

" Script-local setup:

let s:st = rtorrent#_get_state()

let s:common = v:none

function! s:type(id, contains, opts={}, repeat=v:false) abort            "{{{
  if type(a:contains) == v:t_dict
    let s:st.arg_types[a:id] = a:contains
  else
    let type = #{contains: a:contains, repeat: a:repeat, options: a:opts}
    let s:st.arg_types[a:id] = type
    return type
  endif
endfunction "}}}
function! s:methodgroup(group) abort                                     "{{{
  if empty(a:group) || a:group ==# 'END'
    let s:common = #{}
  else
    let s:common = #{group: substitute(a:group, '^\(.\)', '\u\1', '')}
  endif
endfunction "}}}
function! s:validateMethodArg(x) abort                                   "{{{
  let x = type(a:x) == v:t_dict ? a:x : #{type: a:x}
  let x['type'] = get(x, 'type', 'default')->split('|')->sort()->join('|')
  for t in split(x.type, '|')
    let c = get(s:st.arg_types, t)
    if empty(c)
      throw $'Error: no type configuration for type: {t}'
    endif
    let x['contains'] = get(x,'contains',[]) + get(c, 'contains', [])
    if !exists('x.repeat') && get(c, 'repeat', v:false)
      let x['repeat'] = get(c, 'repeat')
    endif
    let x['options'] = get(x, 'options', {})->extend(get(c, 'options'))
  endfor
  eval x['contains']->sort()->uniq()
  return x
endfunction "}}}

" Defaults:
" Types (default)                                                         {{{1
" Default When Unspecified: type for any unspecified argument.{{{
call s:type('default', ['@rtorrentLiteral'])
"}}}
" Primitive:{{{
" A value aka a number (integer)
call s:type('int', ['rtorrentNumber'])
" Booleans are returned as int 0/1 in RPC
let s:bool = s:type('bool', ['rtorrentBool'])
" String literal; may or may not be surrounded by string separators e.g: "..."
let s:str = s:type('str', ['rtorrentString'], #{highlight: 'rtorrentString'})
" Evaluatable command, typed as a string
let s:cmd = s:type('cmd', ['rtorrentStringEval', '@rtorrentCommandEqList'])
"}}}
" Primitive Repeating:{{{
" Remaining allowed arguments are zero or more strings.
call s:type('booleans', copy(s:bool)->extend(#{repeat: v:true}))
" Remaining allowed arguments are zero or more strings.
call s:type('strings', copy(s:str)->extend(#{repeat: v:true}))
" Remaining allowed arguments are zero or more commands (as strings).
call s:type('cmds', copy(s:cmd)->extend(#{repeat: v:true}))
"}}}
" For Specific Methods:{{{
" Time and time interval for e.g. "schedule="
call s:type('time', ['rtorrentTime', 'rtorrentNumber'])
call s:type('interval', ['rtorrentInterval', 'rtorrentNumber'])
" Method name as argument to e.g. method.insert
call s:type('method_name', ['rtorrentMethodNameArg'])
" Method type, e.g. method.insert
call s:type('method_type', ['rtorrentType', 'rtorrentTypeDelimiter'])
"}}}
" Pyroscope Only:{{{
" String argument that is a keyboard key reference, e.g. "&", "^G", "0123", "...", etc.
call s:type('bind_key', ['rtorrentCtrlChar', 'rtorrentOctalKey', 'rtorrentEscapeChar', 'rtorrentStringKey'])
"}}}
"}}}1
" Methods (default)                                                       {{{1
" The '_' catch-all for otherwise unrecognized methods.                   {{{
call s:methodgroup('default')
call rtorrent#methods#add('_', #{pattern: '\h\k*', regex: v:true, args: [#{repeat: v:true}]})
"}}}
" Core: built-in methods found in every version                           {{{
call s:methodgroup('Core')
call rtorrent#methods#add_all({
      \ 'print':    ['strings'],
      \ 'cat':      ['strings'],
      \ 'value':    ['str|int', 'int'],
      \ 'try':      ['cmd'],
      \ 'catch':    ['cmd'],
      \ 'if':       ['int', 'default', 'default'],
      \ 'branch':   ['cmd', 'cmd', 'cmd'],
      \ 'not':      ['bool'],
      \ 'false':    [],
      \ '{and,or}': ['booleans'],
      \ 'do':       ['cmds'],
      \ 'schedule': ['str', 'time', 'interval', 'cmd' ],
      \ '{less,greater,equal}':  ['cmd', 'cmd'],
      \ 'compare':  ['str', 'cmds'],
      \ 'import':   ['str'],
      \ })
call rtorrent#methods#add_all({
      \ 'execute.{throw,nothrow,capture,capture_nothrow}{,.bg}': ['strings'],
      \ 'lua.execute{,.str}': ['str'],
      \})
call rtorrent#methods#add('system.has', ['str'])
call rtorrent#methods#add('d.{hash,name,base_path,base_filename,load_date}', ['str'])
call rtorrent#methods#add('view.filter', ['str', 'cmds'])
call rtorrent#methods#add('view.sort', ['str', 'int'])
call rtorrent#methods#add('view.sort_{new,current}', ['str', 'cmds'])
" Method.*                                                                {{{
call rtorrent#methods#add_all({
      \ 'method.insert':        ['method_name', 'method_type', 'int|cmd'],
      \ 'method.insert.value':  ['method_name', 'int'],
      \ 'method.insert.bool':   ['method_name', 'bool'],
      \ 'method.insert.string': ['method_name', 'str'],
      \ 'method.insert.{simple,c_simple,s_c_simple}': ['method_name', 'cmd'],
      \ 'method.get':           ['method_name'],
      \ 'method.set':           ['method_name', 'cmd'],
      \ 'method.has_key':       ['method_name', 'str'],
      \ 'method.set_key':       ['method_name', 'str', 'cmd'],
      \ 'method.list_keys':     ['method_name'],
      \ 'method.redirect':      ['method_name', 'method_name'],
      \ 'method.erase':         ['method_name'],
      \ })"}}}
" Multicall                                                               {{{
call rtorrent#methods#add('d.multicall2', ['str', 'cmds'])
call rtorrent#methods#add('f.multicall',  ['str', 'str', 'cmds'])
call rtorrent#methods#add('p.multicall',  ['str', 'cmds'])
call rtorrent#methods#add('t.multicall',  ['str', 'cmds'])
"}}}
call s:methodgroup('END')
" }}}
" Arguments (placeholders)                                                {{{
call s:methodgroup('Argument')
call rtorrent#methods#add('argument.{0,1,2,3,4}', #{ args: [] })
call s:methodgroup('END') "}}}
" Math Functions                                                          {{{
call s:methodgroup('math')
call rtorrent#methods#add('math.{add,sub,mul,div,mod,min,max,cnt,avg,med}', #{
      \  args: [#{repeat: v:true, type: 'str|int'}],
      \ })
call s:methodgroup('END') "}}}
" String Functions                                                        {{{
" https://github.com/rakshasa/rtorrent/blob/master/doc/manual/string_functions.md
call s:methodgroup('string')
call rtorrent#methods#add('string.length',                  ['str'])
call rtorrent#methods#add('string.equals',                  ['str', 'strings'])
call rtorrent#methods#add('string.{starts_with,ends_with}', ['str', 'strings'])
call rtorrent#methods#add('string.{contains,contains_i}',   ['str', 'strings'])
call rtorrent#methods#add('string.substr',                  ['str', 'int', 'int', 'str'])
call rtorrent#methods#add('string.split',                   ['str', 'str'])
call rtorrent#methods#add('string.join',                    ['str', 'default'])
call rtorrent#methods#add('string.{lpad,rpad}',             ['str', 'int', 'int'])
call rtorrent#methods#add('string.{strip,lstrip,rstrip}',   ['str', 'strings'])
call rtorrent#methods#add('string.{map,replace}',           ['str', 'default']) " XXX: {old, new}, ...
call s:methodgroup('END')
"}}}
" Pyroscope (rTorrent-PS only)                                            {{{
call s:methodgroup('pyroscope')
call rtorrent#methods#add('pyro.bind_key', ['str', 'bind_key', 'cmd'])
call s:methodgroup('END')"}}}
" }}}1
