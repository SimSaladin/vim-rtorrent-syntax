" ==============================================================================
" First Created: 17 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================
scriptencoding utf-8

let s:st = rtorrent#_get_state()

let s:common = v:none

" Method: Add a single method specification. id: the method name or an unique
" id (specify) opts.pattern instead.
" In opts:
"   id : str
"   pattern : str
"   args : list[method_arg_spec]
"   regex : bool - is pattern a regex (default keyword)
" Arguments:
"   object with keys [type OR contains, repeat bool]
function! rtorrent#methods#add(id, opts, defaults=s:common) abort        "{{{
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

" Methods: add a bunch of methods given as a dict.
function! rtorrent#methods#add_all(commands, common={}) abort            "{{{
  for [k, v] in items(a:commands)
    call rtorrent#methods#add(k, a:common->copy()->extend(type(v) == v:t_dict ? v : #{args: v}))
  endfor
endfunction "}}}

" Define methods for the config.
" Type: Method arguments info for syntax etc.
function! rtorrent#methods#type(id, contains, repeat=v:none) abort       "{{{
  call s:type(a:id, a:contains, a:repeat)
endfunction "}}}

" Load configured methods for use.
function! rtorrent#methods#load() abort                                  "{{{
  call rtorrent#methods#import_methodlist()
  return v:true
endfunction "}}}

" Import method list (see: system.listMethods).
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


function! s:type(id, contains, repeat=v:false) abort                     "{{{
  let s:st.arg_types[a:id] = #{contains: a:contains, repeat: a:repeat}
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
  let x['type']     = get(x, 'type', 'default')->split('|')->sort()->join('|')
  for t in split(x.type, '|')
    let c = get(s:st.arg_types, t)
    if empty(c)
      throw $'Error: no type configuration for type: {t}'
    endif
    let x['contains'] = get(x,'contains',[]) + get(c, 'contains', [])
    if !exists('x.repeat') && get(c, 'repeat', v:false)
      let x['repeat'] = get(c, 'repeat')
    endif
  endfor
  eval x['contains']->sort()->uniq()
  return x
endfunction "}}}

" Defaults for methods and method arguments                               {{{1
" Argument type definitions                                               {{{2
" >> List of syntax groups for an argument when no command-specific config exists.
" Primitive types and the default                                         {{{3

" Default for any unspecified argument
call s:type('default',  ['rtorrentContinue', '@rtorrentLiteral', 'rtorrentString'])

" A value aka a number
call s:type('value',    ['rtorrentNumber'])

" Booleans are just fancy numbers (0 or 1)
call s:type('boolean',  ['rtorrentBool'])

" Related to schedule= etc.                                               {{{3

" XXX: not sure what this is useful for
call s:type('number',   ['rtorrentNumber'])

" Time and time interval for e.g. "schedule="
call s:type('time',     ['rtorrentTime'])
call s:type('interval', ['rtorrentInterval'])

" Related to "method.*":                                                  {{{3
"
" Method name as argument to e.g. method.insert
call s:type('method_name', ['rtorrentMethodNameArg'])

" Method type, e.g. method.insert
call s:type('method_type', ['rtorrentType', 'rtorrentTypeDelimiter'])

" Strings, stringy commands                                               {{{3

" string(s) - Stringy argument; may or may not have begin/end delimiters ('"..."').
"
call s:type('string',   ['rtorrentString', 'rtorrentStringBare'])
call s:type('strings',  ['rtorrentString', 'rtorrentStringBare'], v:true)

" Command (strings)                                                       {{{3
"
" cmd(s) - stringy command (method call)

call s:type('cmd',      ['rtorrentStringEval', '@rtorrentCommandEqList'])
call s:type('cmds',     ['rtorrentStringEval', '@rtorrentCommandEqList'], v:true)

" Pyroscope stuff(?)                                                      {{{3

" String argument that is a keyboard key reference, e.g. "&", "^G", "0123", "...", etc.
"
call s:type('bind_key', ['rtorrentCtrlChar', 'rtorrentOctalKey', 'rtorrentEscapeChar', 'rtorrentStringKey'])

" Method definitions                                                      {{{2
" _: catch-all default for all other methods                              {{{
call rtorrent#methods#add('_', #{pattern: '\h\k*', regex: v:true, args: [#{repeat: v:true}]})
"}}}
" Arguments (placeholders)                                                {{{
call s:methodgroup('Argument')
call rtorrent#methods#add('argument.{0,1,2,3,4}', #{ args: [] })
call s:methodgroup('END')"}}}
" Basic built-in methods found in every version                           {{{
call s:methodgroup('basic')

" Core functions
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

" Execute...{{{
call rtorrent#methods#add_all({
      \ 'execute.{throw,nothrow,capture,capture_nothrow}{,.bg}': [#{repeat: v:true, type: 'string'}],
      \ 'lua.execute{,.str}': ['string'],
      \})
"}}}
" Download
call rtorrent#methods#add('d.{hash,name,base_path,base_filename,load_date}', ['string'])

" Multicall                                                               {{{
call rtorrent#methods#add('d.multicall2', ['string', 'cmds'])
call rtorrent#methods#add('f.multicall',  ['string', 'string', 'cmds'])
call rtorrent#methods#add('p.multicall',  ['string', 'cmds'])
call rtorrent#methods#add('t.multicall',  ['string', 'cmds'])
"}}}

" Views                                                                   {{{
call rtorrent#methods#add('view.filter', ['string', 'cmds'])
call rtorrent#methods#add('view.sort', ['string', 'value'])
call rtorrent#methods#add('view.sort_{new,current}', ['string', 'cmds'])
"}}}

" Method.*                                                                {{{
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
      \ })"}}}

call s:methodgroup('END')"}}}
" Math Functions                                                          {{{
call s:methodgroup('math')
call rtorrent#methods#add('math.{add,sub,mul,div,mod,min,max,cnt,avg,med}', #{
      \  args: [#{repeat: v:true, type: 'string|value'}],
      \ })
call s:methodgroup('END') "}}}
" String Functions                                                        {{{
" https://github.com/rakshasa/rtorrent/blob/master/doc/manual/string_functions.md
call s:methodgroup('string')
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
call s:methodgroup('END')
"}}}
" Pyroscope/rTorrent-PS only                                              {{{
call s:methodgroup('pyroscope')
" pyro.* (rtorrent-ps/pyroscpe only)
call rtorrent#methods#add('pyro.bind_key', ['string', 'bind_key', 'cmd'])
call s:methodgroup('END')"}}}
