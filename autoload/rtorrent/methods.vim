" ==============================================================================
" ~/vim-rtorrent-syntax/autoload/rtorrent/methods.vim
" Description:
" First Created: 17 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================

scriptencoding utf-8

let s:st = rtorrent#_get_state()

"let g:rtorrent_methodlist_file = '~/vim-rtorrent-syntax/methodlist.txt'

let s:arg_value       = ['rtorrentNumber']

" method name as argument to e.g. method.insert
let s:arg_method_name = ['rtorrentMethodNameArg']
let s:arg_method_type = ['rtorrentType', 'rtorrentTypeDelimiter']

" stringy argument; may or may not have begin/end delimiters ('"..."').
let s:arg_string      = ['rtorrentString', 'rtorrentBareString']

" String argument that is a keyboard key reference, e.g. "&", "^G", "0123", "...", etc.
let s:arg_string_key  = ['rtorrentCtrlChar', 'rtorrentOctalKey', 'rtorrentEscapeChar', 'rtorrentStringKey']

" stringy command (method call)
let s:arg_string_cmd  = ['rtorrentStringEval', 'rtorrentCommand']

" List of syntax groups that command arguments always contain.
" In particular in addition to method-specific config.
let s:arg_contains = [
      \ 'rtorrentEscapeChar',
      \ 'rtorrentPP',
      \ 'rtorrentPD',
      \ 'rtorrentPF',
      \ 'rtorrentPC',
      \ 'rtorrentDollarCommand',
      \ ]

" List of syntax groups for an argument when no command-specific config
" exists.
let s:arg_contains_default = ['rtorrentContinue', '@rtorrentLiteral', 'rtorrentString']

let s:st['arg_contains'] = s:arg_contains
let s:st['arg_contains_default'] = s:arg_contains_default

" catch-all default
call rtorrent#declareCmd('ANY', #{pattern: '\h\k*', regex: v:true, args: [#{repeat: v:true}]})

call rtorrent#declareCmds(#{group: 'builtin' }, {
      \ 'if':     [s:arg_value, [], []],
      \ 'branch': [s:arg_string_cmd, s:arg_string_cmd, s:arg_string_cmd],
      \ 'do':     [#{contains: s:arg_string_cmd, repeat: v:true}],
      \ 'cat':    [#{contains: s:arg_string, repeat: v:true}],
      \ 'print':  [#{contains: s:arg_string, repeat: v:true}],
      \ 'try':   [s:arg_string_cmd],
      \ 'catch': [s:arg_string_cmd],
      \ 'value': [s:arg_string + s:arg_value, s:arg_value],
      \ 'schedule': [
      \   s:arg_string,
      \   ['rtorrentTime', 'rtorrentNumber'],
      \   ['rtorrentInterval', 'rtorrentNumber'],
      \   s:arg_string_cmd,
      \ ],
      \ })

call rtorrent#declareCmd('math', #{
      \  pattern: 'math\.\%(add\|sub\|mul\|div\|mod\|min\|max\|cnt\|avg\|med\)',
      \  args: [#{repeat: v:true, contains: ['rtorrentNumber'] + s:arg_string}],
      \  group: 'builtin',
      \ })

call rtorrent#declareCmd('d.multicall2', [s:arg_string, #{contains: s:arg_string_cmd, repeat: v:true}])


call rtorrent#declareCmds(#{group: 'builtin'}, {
      \ 'execute1': #{
      \    pattern: 'execute\.\%(throw\|nothrow\|capture\|capture_nothrow\)\%(\.bg\)\?',
      \    args: [#{repeat:v:true, contains: s:arg_string}],
      \ },
      \ 'lua.execute':     [s:arg_string],
      \ 'lua.execute.str': [s:arg_string],
      \})

call rtorrent#declareCmds(#{group: ''}, {
      \ 'method.insert':        [s:arg_method_name, s:arg_method_type, s:arg_value + s:arg_string_cmd],
      \ 'method.insert.value':  [s:arg_method_name, 'rtorrentNumber'],
      \ 'method.insert.bool':   [s:arg_method_name, 'rtorrentBool'],
      \ 'method.insert.string': [s:arg_method_name, s:arg_string],
      \ 'method\.insert\.\%(\%(s_\)\?c_\)\?simple': [s:arg_method_name, s:arg_string_cmd],
      \ 'method.set_key':       [s:arg_method_name, s:arg_string, s:arg_string_cmd],
      \ 'method.redirect':      [s:arg_method_name, s:arg_method_name],
      \ })

" "view.filter_on = STRING[, STRING[, ...]"
call rtorrent#declareCmd('view.filter', [s:arg_string, s:arg_string_cmd])

" pyro.* (rtorrent-ps/pyroscpe only)
call rtorrent#declareCmd('pyro.bind_key', [ s:arg_string, s:arg_string_key, s:arg_string_cmd ])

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
