" ==============================================================================
" ~/vim-rtorrent-syntax/autoload/rtorrent/methods.vim
" Description:
" First Created: 17 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================

scriptencoding utf-8

let s:st = rtorrent#_get_state()

" For configuration..
"let g:rtorrent_methodlist_file = '~/vim-rtorrent-syntax/methodlist.txt'

" Method arguments info for syntax etc.
let s:ArgTypes = {}
let s:st['arguments'] = s:ArgTypes

" List of syntax groups for an argument when no command-specific config exists.
let s:ArgTypes['default'] = [ 'rtorrentContinue', '@rtorrentLiteral', 'rtorrentString' ]

let s:ArgTypes['value'] = ['rtorrentNumber']
let s:ArgTypes['boolean'] = ['rtorrentBool']

" method name as argument to e.g. method.insert
let s:ArgTypes['method_name'] = ['rtorrentMethodNameArg']

" method type, e.g. method.insert
let s:ArgTypes['method_type'] = ['rtorrentType', 'rtorrentTypeDelimiter']

" stringy argument; may or may not have begin/end delimiters ('"..."').
let s:ArgTypes['string'] = ['rtorrentString', 'rtorrentBareString']
let s:ArgTypes['string|value'] = ['rtorrentString', 'rtorrentBareString', 'rtorrentValue']

" stringy command (method call)
let s:ArgTypes['eval_string'] = ['rtorrentStringEval', 'rtorrentCommand']
let s:ArgTypes['value|eval_string'] = ['rtorrentStringEval', 'rtorrentCommand']

" String argument that is a keyboard key reference, e.g. "&", "^G", "0123", "...", etc.
let s:ArgTypes['bind_key'] = ['rtorrentCtrlChar', 'rtorrentOctalKey', 'rtorrentEscapeChar', 'rtorrentStringKey']

let s:ArgTypes['interval|number'] = ['rtorrentInterval', 'rtorrentNumber']
let s:ArgTypes['datetime|number'] = ['rtorrentTime', 'rtorrentNumber']

" List of syntax groups that command arguments always contain.
" In particular in addition to method-specific config.
let s:arg_contains = ['@rtorrentArgumentList']

" Old to be refactored...
let s:st['arg_contains'] = s:arg_contains
let s:st['arg_contains_default'] = s:ArgTypes.default

" catch-all default
call rtorrent#add_method('ANY', #{pattern: '\h\k*', regex: v:true, args: [#{repeat: v:true}]})

call rtorrent#add_methods(#{group: 'builtin' }, {
      \ 'if':     ['value', 'default', 'default'],
      \ 'branch': ['eval_string', 'eval_string', 'eval_string'],
      \ 'do':     [#{type: 'eval_string', repeat: v:true}],
      \ 'cat':    [#{type: 'string', repeat: v:true}],
      \ 'print':  [#{type: 'string', repeat: v:true}],
      \ 'try':   ['eval_string'],
      \ 'catch': ['eval_string'],
      \ 'value': ['string|value', 'value'],
      \ 'schedule': ['string', 'datetime|number', 'interval|number', 'eval_string' ],
      \ })

call rtorrent#add_method('math', #{
      \  pattern: 'math\.\%(add\|sub\|mul\|div\|mod\|min\|max\|cnt\|avg\|med\)',
      \  args: [#{repeat: v:true, type: 'string|value'}],
      \  group: 'builtin',
      \ })

call rtorrent#add_method('d.multicall2', ['string', #{type: 'eval_string', repeat: v:true}])


call rtorrent#add_methods(#{group: 'builtin'}, {
      \ 'execute1': #{
      \    pattern: 'execute\.\%(throw\|nothrow\|capture\|capture_nothrow\)\%(\.bg\)\?',
      \    args: [#{repeat:v:true, type: 'string'}],
      \ },
      \ 'lua.execute':     ['string'],
      \ 'lua.execute.str': ['string'],
      \})

call rtorrent#add_methods(#{group: ''}, {
      \ 'method.insert':        ['method_name', 'method_type', 'value|eval_string'],
      \ 'method.insert.value':  ['method_name', 'value'],
      \ 'method.insert.bool':   ['method_name', 'boolean'],
      \ 'method.insert.string': ['method_name', 'string'],
      \ 'method\.insert\.\%(\%(s_\)\?c_\)\?simple': ['method_name', 'eval_string'],
      \ 'method.set_key':       ['method_name', 'string', 'eval_string'],
      \ 'method.redirect':      ['method_name', 'method_name'],
      \ })

" "view.filter_on = STRING[, STRING[, ...]"
call rtorrent#add_method('view.filter', ['string', 'eval_string'])

" pyro.* (rtorrent-ps/pyroscpe only)
call rtorrent#add_method('pyro.bind_key', [ 'string', 'bind_key', 'eval_string' ])

function! rtorrent#methods#load() abort                                  "{{{
  call rtorrent#methods#import_methodlist()
  return v:true
endfunction "}}}

function! rtorrent#methods#import_methodlist(file=v:none) abort          "{{{
  let file = empty(a:file) ? get(g:, 'rtorrent_methodlist_file', globpath(&rtp, 'data/rtorrent/methodlist.txt')) : a:file
  if empty(file)
    throw "Could not locate method list file in rtp! data/rtorrent/methodlist.txt!"
  endif
  let lines = readfile(expand(file))
  let s:st['known_method_names'] = lines
  return v:true
endfunction "}}}
