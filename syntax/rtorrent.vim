" ==============================================================================
" Vim syntax file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" Notes                                                                   {{{1
" A "(...)" instantiates an internal "torrent" with a function flag for
" runtime evaluation and command execution. Aka function evaluation.
"
" A "((...))" escapes the function object when pasing it directly as an
" argument to commands like "method.set_key", "schedule", event triggers.
"
" A "{...}" make a list object.
"
" A "{(...)}" wraps and escapes embedded function objects so you don't need to
" individually double quote or double-parenthesize each nested function block. 
"
" # Passes the block as a list-wrapped function, preventing argument parsing issues inside the shell command
" method.set_key = event.download.erased, rm_files, {(branch, ((d.custom, incomplete)), ((execute, rm, -rf, --, (d.base_path) )) )}
" }}}1
" ==============================================================================
" INTRO                                                                   {{{1
scriptencoding utf-8
if exists('b:current_syntax')
  finish
endif
let s:cpo_save = &cpoptions
set cpoptions&vim
"}}}1
" Settings                                                                {{{1

" Nesting strings / braces / parentheses:
"
"   String:      S{n} -> S{n+1}: all except [S]    reset to 1
"   PP:          P{N} -> P{n+1}: all except [S, P] reset to 1
"   PD:          D{N} -> D{n+1}: all except [S, D] reset to 1
"   PF:          F{N} -> F{n+1}: all except [S, F] reset to 1
"   PC:          C{N} -> C{n+1}: all except [S, C] reset to 1
"
"   group prefix "rtorrentS{strLevel}[{parensType}{parensLevel}]"
"
let g:rtorrent_syntax_nested_strings = get(g:, 'rtorrent_syntax_nested_strings', 3) " \"....\"
let g:rtorrent_syntax_nested_parens  = get(g:, 'rtorrent_syntax_nested_parens',  4) " (...)
let g:rtorrent_syntax_nested_dparens = get(g:, 'rtorrent_syntax_nested_dparens', 3) " ((...))
let g:rtorrent_syntax_nested_braces  = get(g:, 'rtorrent_syntax_nested_braces',  2) " {...}
let g:rtorrent_syntax_nested_flist   = get(g:, 'rtorrent_syntax_nested_flist',   2) " {(...)}

let s:rtorrent_syntax_nested = #{
      \ C: g:rtorrent_syntax_nested_braces,
      \ D: g:rtorrent_syntax_nested_dparens,
      \ F: g:rtorrent_syntax_nested_flist,
      \ P: g:rtorrent_syntax_nested_parens,
      \ S: g:rtorrent_syntax_nested_strings,
      \}

let s:parens = ['rtorrentPP', 'rtorrentPD', 'rtorrentPF', 'rtorrentPC']

" Optionally may be set to define rules for additional commands.
"
" Example:
"
"   let g:rtorrent_syntax_commands['my.command'] = #{
"         \ args: [
"         \   #{contains: ['Group1', 'Group2']},
"         \   #{contains: ['Arg2'], repeats: v:true},
"         \ ]}
"
let g:rtorrent_syntax_commands = get(g:, 'rtorrent_syntax_commands', {})

" Groups that have variants for different nested levels, e.g. rtorrentCommand -> rtorrentS1Command
let s:nested_groups = 'Command\|CommandComma\|DollarCommand\|String\|StringEval\|P[PDFCS]'

" Helpers                                                                 {{{1
" Hierarchical parens/braces/strings                                      {{{2
function! s:mkNestedParens(type, args = {}) abort                         "{{{
  " @param args.start      pattern
  " @param args.end        pattern
  " @param args.limit      number (1)
  " @param args.contains   string | list[string] | (lvl:number -> (list[string] | string))
  " @param args.matchgroup string | (lvl:number -> string)
  " @param args.options    string | list[string]
  " @param args.namebase   string ('')

  let namebase = 'rtorrent' .. s:GetAs(a:args, 'namebase', '') .. a:type
  let limit    = s:GetAs(a:args, 'limit', 1)
  let options  = s:GetAs(a:args, 'options', [], v:t_list) + ['contained', 'keepend', 'extend', 'fold']

  for nest in s:nestRange(a:type, v:true)
    let group      = s:nest(nest, namebase)
    let lvl        = get(nest, a:type, 1)
    let matchgroup = s:GetAs(a:args, 'matchgroup', 'rtorrent' .. s:GetAs(a:args, 'namebase', '') .. a:type .. 'Delimiter' .. lvl, v:t_string, lvl)
    let contains   = s:GetAs(a:args, 'contains', [], v:t_list, nest, limit > 1 ? {x -> [x, namebase]} : v:none)
    execute 'syn region' group join(options, ' ')
          \ 'contains='   .. join(s:nestGroups(nest->extend({a:type: lvl + 1}), contains), ',')
          \ 'matchgroup=' .. matchgroup
          \ 'start="'     .. s:GetAs(a:args, 'start', '(') .. '"'
          \ 'end="'       .. s:GetAs(a:args, 'end', ')') .. '"'
          \ 'end="\\\@1<!\_$"'
  endfor
endfunction"}}}

function! s:mkNestedStrings(base, args = {}) abort                        "{{{
  " @param args.limit      number (1)
  " @param args.matchgroup string | (level:number -> string)
  " @param args.contains   list[string] | (level:number -> list[string])
  " @param args.options
  let limit = s:GetAs(a:args, 'limit', 1)

  for nest in s:nestRange([], v:true) " #{P:1, D:1, F:1})
    let lvl        = get(nest, 'S')
    let matchgroup = s:GetAs(a:args, 'matchgroup', a:base .. 'Delimiter' .. lvl, v:t_string, lvl)
    let contains   = s:GetAs(a:args, 'contains', [], v:t_list, lvl, lvl < limit ? {x -> [x, a:base]} : v:none)
    let group      = s:nest(nest, a:base)
    call s:mkStringRegion(group, lvl, nest->extend(#{S: lvl + 1}), matchgroup, contains, s:GetAs(a:args, 'options', []))
    exe 'hi def link' group a:base .. lvl
    if matchgroup !=# a:base .. lvl
      execute 'hi def link' matchgroup a:base .. lvl
      "execute 'hi def link' matchgroup lvl == 1 ? 'StringDelimiter' : (a:base .. lvl)
    endif
  endfor
endfunction"}}}

function! s:mkStringRegion(name, lvl, nest, mgroup, contains, opts) abort "{{{
  let xs  = [a:name]
  let xs += ['contained', 'keepend', 'extend'] + a:opts
  let xs += ['fold']
  let xs += ['contains='   .. join(s:nestGroups(a:nest, a:contains), ',')]
  let xs += ['matchgroup=' .. a:mgroup]
  let xs += ['start=+'     .. s:GetStringDelimPat('"', a:lvl) .. '+']
  let xs += ['end=+'       .. s:GetStringDelimPat('"', a:lvl, a:lvl + 1) .. '+']
  " Alternative end patterns: EOF without line-continuation,
  " outer string(s) end (no closing delimiter)
  let xs += ['matchgroup=NONE']
  let xs += ['end=+\\\@1<!\_$+']
  let xs += map(range(2, a:lvl), {_,l -> 'end=+' .. s:GetStringDelimPat('"', l - 1) .. '+me=s-1'})
  execute 'syn region' join(xs, ' ')
endfunction"}}}

function! s:GetStringDelimPat(char, depth, depth2 = a:depth) abort        "{{{
  let escL = 0
  for i in range(1, a:depth - 1)
    let escL *= 2
    let escL += 1
  endfor
  return '\%(' .. '\%(\_^\|[^\\]\)\%(' .. s:escN((escL + 1) * 2) .. '\)*\)\@<=' .. s:escN(escL) .. a:char
endfunction"}}}

" Method calls                                                            {{{2

function! s:mkCommands(cmds, opts = {}) abort                             "{{{
  for [k, x] in items(a:cmds)
    call s:mkCommand(k, (type(x) == v:t_list ? #{args: x} : x)->copy()->extend(a:opts))
  endfor
endfunction "}}}

function! s:mkCommand(id, opts) abort                                     "{{{
  " @param id string
  "     Name of the command. Matched literally, unless opts.regex is set.
  " @param opts.args list[ArgumentSpec]  ([])
  "     List of arguments the command expects and their syntax & highlight
  "     configurations.
  " @param opts.regex bool (v:false)
  "     if true, 'id' is expected to be a pattern that is matched exactly
  " @param opts.nameGroup (or group) string
  "     Command group name (command name prefix). Used to setup command name
  "     highlighting.
  let slug      = substitute(a:id, '\W\+', '_', 'g')
  let args      = get(a:opts, 'args', [])
  let pattern   = get(a:opts, 'pattern', a:id)
  let regex     = get(a:opts, 'regex', pattern =~# '[^[:alnum:]_.]' ? v:true : v:false)
  if !regex
    let pattern = escape(pattern, '.')
  else
    let pattern = '\%(' .. pattern .. '\)'
  endif
  "let nameGroup = get(a:opts, 'nameGroup', get(a:opts, 'group', !regex ? substitute(a:id, '^\(\w\+\).*', '\1', '') : slug))
  let nameGroup = get(a:opts, 'nameGroup', get(a:opts, 'group', ''))

  " Add syntax item for the command name
  if !empty(nameGroup)
    if !regex
      exe 'syn keyword rtorrentCmds_' .. nameGroup 'contained containedin=rtorrentMethodName' a:id
    else
      exe 'syn match   rtorrentCmds_' .. nameGroup 'contained containedin=rtorrentMethodName' '"\<' .. pattern .. '\>"' 'display'
    endif
  endif
  for nest in s:nestRange()
    call s:mkCommandIn(slug, pattern, nest, args)
  endfor
endfunction"}}}

function! s:mkCommandIn(slug, pat, nest, args) abort                      "{{{
  let group = s:nest(a:nest)
  let nextgroup = s:mkArgs(a:args, a:nest)
  " cmd = ...
  exe 'syn match' group .. 'Command'       '/' .. a:pat .. '\s*=\%(\s*\\\n\)*/'
        \ 'contained transparent contains=@rtorrentMethodBeginList skipwhite nextgroup=' .. nextgroup
  " (cmd, ...
  exe 'syn match' group .. 'CommandComma'  '/\%(\%([,]\)\s*\)\@<!' .. a:pat .. '\%(\s\|\\\n\)*,\%(\s\|\\\n\)*/'
        \ 'contained transparent contains=@rtorrentMethodBeginList skipwhite nextgroup=' .. nextgroup
  " $cmd=
  exe 'syn match' group .. 'DollarCommand' '/\\\@1<!\$' .. a:pat .. '\s*=\%(\s*\\\n\)*/'
        \ 'contained transparent contains=@rtorrentMethodBeginList skipwhite nextgroup=' .. nextgroup
endfunction "}}}

function! s:mkArgs(args, nest = {}) abort                                 "{{{
  let neststr = s:nest(a:nest)
  if !exists('s:ARGS[neststr]')
    let s:ARGS[neststr] = []
  endif
  let cache = s:ARGS[neststr]

  let args = []
  for x in a:args
    let opts = type(x) == v:t_string ? #{contains:[x]} : type(x) == v:t_list ? #{contains: x} : x->copy()
    let opts['contains'] = (get(opts, 'contains', s:arg_contains_default) + s:arg_contains)->sort()->uniq()
    let args += [opts]
  endfor

  " Cached
  for [i, x] in items(cache)
    let [v, n] = x
    if v ==# args
      return n
    endif
  endfor

  " New
  return s:mkArg(neststr .. 'Args', v:none, a:nest, args[0], args[1:], neststr)
endfunction "}}}

function! s:mkArg(name, pos, nest={}, opts={}, next=[], neststr='') abort "{{{
  " @param opts.repeat bool
  " @param opts.contains list[string]
  " @param opts.nextgroup list[string] []
  " @param opts.options    list[string] ([])
  let repeat    = get(a:opts, 'repeat', v:false)
  let contains  = get(a:opts, 'contains', [])
  let options   = get(a:opts, 'options', []) + ['transparent', 'keepend', 'skipwhite']
  let next = v:none
  if !empty(a:next)
    for [i, x] in items(s:ARGS[a:neststr])
      let [v, n] = x
      if v ==# a:next
        let next = n
        break
      endif
    endfor
    if empty(next)
      let next = s:mkArg(a:name, v:none, a:nest, a:next[0], a:next[1:], a:neststr)
    endif
  endif
  let name = a:name .. (s:ARGS[a:neststr]->len() + 1)
  let nextgroup = repeat ? [name] : get(a:opts, 'nextgroup', next)
  let s:ARGS[a:neststr] += [ [[a:opts] + a:next, name] ]
  let commaArgs = get(a:nest, 'C', 1) <= 1
  execute 'syn region' name 'contained' join(options, ' ')
        \ commaArgs ? 'matchgroup=rtorrentDelimiter start=+,+' : ''
        \ 'matchgroup=NONE'
        \ 'start=+[^,[:space:][:cntrl:]]+rs=s-1'
        \ 'end=+,+ end=+\_$+ end=+\ze,+'
        \ 'matchgroup=rtorrentDelimiter'
        \ 'end=+\%(\s\|\\\n\)*\%(\\\)\@<![)};]+me=e-1'
        \ 'end=+\%(\s\|\\\n\)*,\%(\s\|\\\n\)*+'
        \ !empty(contains)  ? 'contains='  .. join(s:nestGroups(a:nest, contains), ',') : ''
        \ !empty(nextgroup) ? 'nextgroup=rtorrentCommaEnd,' .. join(s:nestGroups(a:nest, nextgroup), ',') : ''
  return name
endfunction"}}}

" Generic                                                                 {{{2
function! s:nest(nest, group = '') abort                                  "{{{
  let limits = s:rtorrent_syntax_nested
  let group = 'rtorrentS' .. min([get(a:nest, 'S', 1), limits.S])
  for k in ['F', 'D', 'P', 'C']
    let lvl = (get(a:nest, k, 1) - 1) % limits[k] + 1
    if lvl > 1
      let group ..= k .. lvl
    endif
  endfor
  return group .. substitute(a:group, '^rtorrent\%(S\d\+\)\?', '', '')
endfunction "}}}

function! s:nestGroups(nest, xs) abort                                    "{{{
  let prefix  = s:nest(a:nest)
  let prefixS = s:nest(#{S: get(a:nest, 'S', 1)})
  return map((type(a:xs) == v:t_list ? a:xs->copy() : [a:xs]), { _, v ->
        \ (v ==# 'rtorrentPP' && get(a:nest, 'P', 1) > 1) ? substitute(v, '^rtorrent', prefix, '') :
        \ (v ==# 'rtorrentPD' && get(a:nest, 'D', 1) > 1) ? substitute(v, '^rtorrent', prefix, '') :
        \ (v ==# 'rtorrentPF' && get(a:nest, 'F', 1) > 1) ? substitute(v, '^rtorrent', prefix, '') :
        \ (v ==# 'rtorrentPC' && get(a:nest, 'C', 1) > 1) ? substitute(v, '^rtorrent', prefix, '') :
        \ (v =~# '^rtorrent\%(P[PDFC]\|BareString\|EscapeChar\|String\|StringEval\)$') ? substitute(v, '^rtorrent', prefixS, '') :
        \ (v =~# '^rtorrent\%(' .. s:nested_groups .. '\)$') ? substitute(v, '^rtorrent', prefix, '') : v })
endfunction "}}}

function! s:nestRange(key=['P','D','F','C'], S=v:true, fixed={}) abort    "{{{
  let res = []
  for S in a:S ? range(1, s:rtorrent_syntax_nested.S) : [get(fixed, 'S', 1)]
    let res += [#{S: S}]
    for k in flatten([a:key])
      for v in range(2, s:rtorrent_syntax_nested[k])
        let res += [{'S': S, k: v}]
      endfor
    endfor
  endfor
  return res
endfunction "}}}

function! s:GetWith(obj, k, def, args, f={x -> x}) abort                  "{{{
  let V = get(a:obj, a:k, a:def)
  return type(V) == v:t_func ? call(V, a:args) : a:f(V)
endfunction "}}}

function! s:GetAs(obj, k, def=v:none, t=v:none, args=[], f=v:none) abort  "{{{
  let args = type(a:args) == v:t_list ? a:args : [a:args]
  if a:t == v:t_list
    return flatten(s:GetWith(a:obj, a:k, a:def, args, a:f != v:none ? a:f : {x -> [x]}), 1)
  else
    return s:GetWith(a:obj, a:k, a:def, args)
  endif
endfunction "}}}

function! s:escN(n) abort                                                 "{{{
  return '\\\{' .. a:n .. '}'
endfunction "}}}

function! s:escchar(d, char) abort                                        "{{{
  let n = 0
  for i in range(0, a:d)
    let n = (n * 2) + 1
  endfor
  return a:char == '\' ? s:escN(n + 1) : (s:escN(n) .. a:char)
endfunction "}}}

function! s:defaultNestedHL(prefix, start, end) abort                     "{{{
  " Rotate nested delimiter colors
  for i in range(a:start, max([a:start - 1, a:end]))
    exe 'hi def link' a:prefix .. i a:prefix .. i % a:start + 1
  endfor
endfunction "}}}

" Literals                                                                {{{1
syn cluster rtorrentLiteral contains=rtorrentBool,rtorrentNumber,rtorrentSize,rtorrentCtrlChar

" Bool: boolean (as keyword)                                              {{{2
syn keyword rtorrentBool true false yes no on off enable disable contained

" Number: Number without unit suffix: "123", "-300", "1.2346".            {{{2
syn match   rtorrentNumber   "-\?\<\d\+\%(\.\d\+\)\?\>"   contained display

" Size: Size or rate with a unit suffix. "120K", "12534M".                {{{2
syn match   rtorrentSize     "\c\<\d\+[KMG]\?\>"          contained contains=rtorrentUnit display
syn match   rtorrentUnit     "\a\+"                       contained display

" StringKey: keyboard key as a string                                     {{{2
" invalid: " 22 , 2c ( 28 ; 3b \ 5c
syn match   rtorrentStringKey +[!\x23-\x27)*+\x2d-\x3a\x3c-\x5b\x5d-\x7a|}~]+ contained display
" XXX: does not account for string nesting
syn region  rtorrentStringKey matchgroup=rtorrentStringDelimiter1 start=+"+ skip=+\\\@<!\\"+ end=+"+ contained contains=rtorrentCtrlChar,rtorrentOctalKey,rtorrentS1EscapeChar oneline display

" CtrlChar: Control character (e.g. Ctrl+KEY): "^Q", "^A".                {{{2
" invalid: , 2c ; 3b \
syn match   rtorrentCtrlChar +\^[\x21-\x2b\x2d-\x3a\x3c-\x5b\x5d-\x7e]+ contained display

" OctalKey: 4-digit octal used to refer to special keys                   {{{2
" E.g. "5424"
syn match   rtorrentOctalKey +\<\o\{4}\>+ contained display

" Time: time specification e.g. "hh:mm[:ss]".                             {{{2
" ...as recognized by (at least) "schedule="
" TODO: only as argument
syn match rtorrentTime        +\<\d\+\%(:\d\+\)\{1,2}\>+ contained contains=rtorrentTimeHours transparent display
syn match rtorrentTimeDays    +\d\+:+ contained contains=rtorrentTypeDelimiter nextgroup=rtorrentTimeHours   display
syn match rtorrentTimeHours   +\d\+:+ contained contains=rtorrentTypeDelimiter nextgroup=rtorrentTimeMinutes display
syn match rtorrentTimeMinutes +\d\++  contained display
syn match rtorrentTimeMinutes +\d\+:+ contained contains=rtorrentTypeDelimiter nextgroup=rtorrentTimeSeconds display
syn match rtorrentTimeSeconds +\d\++  contained display

" Interval: time interval e.g. "[dd:]hh:mm[:ss]".                         {{{2
" TODO: only as argument
syn match rtorrentInterval    +\<\d\+\%(:\d\+\)\{1,2}\>+ contained contains=rtorrentTimeHours transparent display
syn match rtorrentInterval    +\<\d\+\%(:\d\+\)\{3}\>+   contained contains=rtorrentTimeDays  transparent display

" Strings                                                                 {{{1
" EscapeChar: escaped character inside string literal                     {{{2
" NOTE important to define before nested string patterns
" 1: \"       \{1}
" 2: \\\"     \{3}
" 3: \\\\\\\" \{7}
" 4: ...      \{15}

let s:escL = 0
for i in range(1, 3)
  let s:escL = (s:escL * 2) + 1
  exe 'syn match rtorrentS' .. i ..  'EscapeChar' 'contained'
        \ '"' .. '\%(\%(\_^\|[^\\]\)\%('.. s:escN(s:escL + 1) ..'\)*\)\@<=' .. s:escN(s:escL) .. '.' .. '"'
  exe 'hi def link rtorrentS' .. i ..  'EscapeChar' 'rtorrentEscapeChar' .. i
  exe 'hi def link rtorrentEscapeChar' .. i 'rtorrentEscapeChar'
endfor

" String: Strings (nested) that do not contain commands                   {{{2
call s:mkNestedStrings('rtorrentString', #{
      \ limit: g:rtorrent_syntax_nested_strings,
      \ contains: {l -> [
      \   '@Spell',
      \   'rtorrentContinue',
      \   'rtorrentS' .. l .. 'EscapeChar',
      \   'rtorrentString',
      \   'rtorrentDollarCommand',
      \ ]},
      \})

" StringEval: Strings (nested) that contain statements                    {{{2
call s:mkNestedStrings('rtorrentStringEval', #{
      \ limit: g:rtorrent_syntax_nested_strings,
      \ matchgroup: {l -> 'rtorrentStringDelimiter' .. l},
      \ contains: { l -> [
      \   'rtorrentS' .. (l + 1) .. 'EscapeChar',
      \   'rtorrentContinue',
      \   'rtorrentDelimiter',
      \   '@rtorrentLiteral',
      \   'rtorrentPP',
      \   'rtorrentPD',
      \   'rtorrentPC',
      \   'rtorrentCommand',
      \   'rtorrentDollarCommand',
      \ ] + (l < g:rtorrent_syntax_nested_strings ? ['rtorrentString'] : []) },
      \ options: ['transparent'],
      \})

" TOP                                                                     {{{1

let s:ARGS = {}

syn cluster rtorrentMethodBeginList contains=rtorrentMethodName,rtorrentContinue,rtorrentEq,rtorrentDollar,rtorrentDelimiter

syn cluster rtorrentParensDelimList contains=rtorrentContinue,rtorrentDelimiter

" Statement: Transparent syntax item for one top-level statement
" E.g.  "foo = bar\..."
syn region rtorrentStatement start=+\_^[a-zA-Z_]+ skip=+\\\n+ end=+\_$+ contains=rtorrentS1Command,@NoSpell keepend transparent fold

" Comments                                                                {{{2
syn region rtorrentComment start=+\%(\\\n\)\@2<!\_^\s*#+ skip=+\n\s*#+ end=+\_$+ keepend fold contains=@Spell,rtorrentTodo
syn keyword rtorrentTodo FIXME NOTE TODO XXX contained

" Braces & Parentheses                                                    {{{1

let s:plookbehind = '\%(\\[^\\"[:space:]]*\|[^,=({[:space:]]\)\@<!'

" PC: Curly braces i.e. command lists. "{ ... }"
call s:mkNestedParens('C', #{
      \ start: s:plookbehind .. '{',
      \ end: '}',
      \ limit: g:rtorrent_syntax_nested_braces,
      \ contains: ['@rtorrentParensDelimList', 'rtorrentCommand'] + s:parens
      \   + ['rtorrentString', 'rtorrentBareString'],
      \ namebase: 'P',
      \})

" PP: single parentheses; command eval "( <cmd>[, <arg>...] )".
call s:mkNestedParens('P', #{
      \ start: s:plookbehind .. '(',
      \ end: ')',
      \ limit: g:rtorrent_syntax_nested_parens,
      \ contains: ['@rtorrentParensDelimList', 'rtorrentCommandComma'] + s:parens,
      \ namebase: 'P',
      \})

" PF: Wrapped function lists; multi-layered "{( ... )}".
" The lookahead in start= is to avoid matching (some instances of) "{(...), ...}"
" ie. parentheses '()' nested inside braces '{}'
call s:mkNestedParens('F', #{
      \ start: s:plookbehind .. '{(' .. '\%(\%([^{()}]*\)\{-})\%([^}]\|\_$\)\)\@!',
      \ end: ')}',
      \ limit: g:rtorrent_syntax_nested_flist,
      \ contains: ['@rtorrentParensDelimList', 'rtorrentCommandComma'] + s:parens,
      \ namebase: 'P',
      \})

" PD: Double parens; deferred command: "((<command>[, <args>...]))".
call s:mkNestedParens('D', #{
      \ start: s:plookbehind .. '((\%([^()]\{-})\%([^)]\|\_$\)\)\@!', end: '))',
      \ limit: g:rtorrent_syntax_nested_dparens,
      \ contains: ['@rtorrentParensDelimList', 'rtorrentCommandComma'] + s:parens,
      \ namebase: 'P',
      \})

" Operators & Delimiters                                                  {{{1
" These should be defined fairly late for sufficient priority
syn match rtorrentEq             "="     contained display
syn match rtorrentDollar         "\$"    contained display
syn match rtorrentContinue       "\\\n"  contained
syn match rtorrentDelimiter      "[,;]"  contained display
syn match rtorrentDot            +\.+    contained display

" MethodName: Name of the method in a function call                       {{{1
syn match rtorrentMethodName  +\h\k*+   contained display contains=rtorrentMethodScope

syn match rtorrentMethodScope +\h\k*\.+ contained display contains=rtorrentDot

" Arguments                                                               {{{1

" Match a comma at the end of the line in e.g. "bind.key = ctrl,x,"
syn match rtorrentCommaEnd +\s*,\_$+ contained
hi def link rtorrentCommaEnd rtorrentDelimiter

" When is an argument for e.g. method.set
syn match rtorrentMethodNameArg +\h\k*+   contained display
syn match rtorrentMethodNameArg +"\h\k*"+ contained display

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

" BareString: Strings that are not surrounded by quote delimiters.        {{{2
" Treated as a string implicitly.
" NOTE really should not match beginning whitespace! overrides method calls
" otherwise.
let s:escL = 0
for i in range(1, 3)
  let s:escL *= 2
  let s:escL += 1
  let s:esc = '\\\{'.. s:escL ..'}'
  exe 'syn match rtorrentS' .. i ..  'BareString'
        \ '+'.. '\%([\\"[:alnum:]]\)\@1<!' .. '\%([^",{([:cntrl:][:space:]]\)\@=' .. '\%([^\\,[:cntrl:][:space:]]\|' .. s:esc .. '.\)\+' ..'+'
        \ 'contained contains=rtorrentS' .. i ..  'EscapeChar,rtorrentCtrlChar'
  exe 'hi def link rtorrentS' .. i ..  'BareString' 'rtorrentString' .. i
endfor

" Type: Types used in e.g. method.insert=                                 {{{2
" "simple", "string", "static", etc.
syn keyword rtorrentType simple string const private value multi rlookup static contained nextgroup=rtorrentTypeDelimiter skipwhite
syn match   rtorrentTypeDelimiter "[-:|]" contained display

" Commands                                                                {{{1

" Commands in parentheses with zero arguments (cmd)
for nest in s:nestRange()
  exe 'syn match' s:nest(nest, 'rtorrentCommandComma') '/\h\k*\%(\s\|\\\n\)*\ze\%()\|\_$\)/'
        \ 'contained transparent contains=@rtorrentMethodBeginList display'
endfor

" catch-all default
call s:mkCommands({'ANY': #{
      \ pattern: '\h\k*',
      \ regex: v:true,
      \ args: [#{repeat: v:true}],
      \}})

" Builtins                                                                {{{2

" "if = <cond>, <then>, <elif_else>"
" "schedule = <name>, <time>, <time>, <command>"

call s:mkCommands({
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
      \ }, #{group: 'builtin' })

call s:mkCommands({'math': #{
      \  pattern: 'math\.\%(add\|sub\|mul\|div\|mod\|min\|max\|cnt\|avg\|med\)',
      \  regex: v:true,
      \  args: [#{repeat: v:true, contains: ['rtorrentNumber'] + s:arg_string}],
      \  group: 'builtin',
      \ }})

syn keyword rtorrentCmds_builtin contained containedin=rtorrentMethodName
      \ convert.date
      \ convert.elapsed_time
      \ convert.time
      \ convert.time_delta
      \ file.append
      \ group.insert
      \ import
      \ import.return
      \ try_import
      \ schedule.remove
      \ if and or not less greater equal compare
      \ false
      \ match
      \ elapsed.less
      \ elapsed.greater

" string.*                                                                {{{3
syn keyword rtorrentCmds_string contained containedin=rtorrentMethodName
      \ string.length
      \ string.substr
      \ string.split
      \ string.join
      \ string.map
      \ string.replace
      \ string.equals
      \ string.starts_with
      \ string.ends_with
      \ string.contains
      \ string.contains_i
      \ string.lpad
      \ string.rpad
      \ string.strip
      \ string.lstrip
      \ string.rstrip

" system.*                                                                {{{3
syn keyword rtorrentCmds_system contained containedin=rtorrentMethodName
      \ system.has
      \ system.pid
      \ system.cwd
      \ system.cwd.set
      \ system.hostname
      \ system.env
      \ system.env.default
      \ system.time
      \ system.time_seconds
      \ system.time_usecs

" argument.*                                                              {{{2
syn keyword rtorrentCmds_argument contained containedin=rtorrentMethodName
      \ argument.0 argument.1 argument.2 argument.3

" d.*                                                                     {{{2

call s:mkCommands({
      \ 'd.multicall2': [
      \   s:arg_string,
      \   #{contains: s:arg_string_cmd, repeat: v:true},
      \ ],
      \ })

syn keyword rtorrentCmds_d contained containedin=rtorrentMethodName
      \ d.custom
      \ d.custom.if_z
      \ d.custom.items
      \ d.custom.keys
      \ d.custom.set
      \ d.custom_throw
      \ d.multicall.filtered

" execute.*                                                               {{{2
syn keyword rtorrentCmds_execute contained containedin=rtorrentMethodName
      \ execute.raw
      \ execute.raw.bg
      \ execute.raw_nothrow
      \ execute.raw_nothrow.bg
      \ execute.system
      \ execute.system.bg
      \ execute.system_nothrow
      \ execute.system_nothrow.bg
      \ execute.system_capture
      \ execute.system_capture_nothrow

call s:mkCommands({
      \ 'execute1': #{
      \    pattern: 'execute\.\%(throw\|nothrow\|capture\|capture_nothrow\)\%(\.bg\)\?',
      \    args: [#{repeat:v:true, contains: s:arg_string}],
      \ },
      \ 'lua.execute':     [s:arg_string],
      \ 'lua.execute.str': [s:arg_string],
      \}, #{group: 'builtin'})

" f.*                                                                     {{{2
syn keyword rtorrentCmds_f contained containedin=rtorrentMethodName
      \ f.multicall

" p.*                                                                     {{{2
syn keyword rtorrentCmds_p contained containedin=rtorrentMethodName
      \ p.multicall
      \ p.call_target

" log.*                                                                   {{{2
syn keyword rtorrentCmds_log contained containedin=rtorrentMethodName
      \ log.add_output
      \ log.append_file
      \ log.append_file.flush
      \ log.append_gz_file
      \ log.close
      \ log.execute
      \ log.open_file
      \ log.open_file.flush
      \ log.open_file_pid
      \ log.open_gz_file
      \ log.open_gz_file_pid
      \ log.rpc

" method.*                                                                {{{2

call s:mkCommands({
      \ 'method.insert':        [s:arg_method_name, s:arg_method_type, s:arg_value + s:arg_string_cmd],
      \ 'method.insert.value':  [s:arg_method_name, 'rtorrentNumber'],
      \ 'method.insert.bool':   [s:arg_method_name, 'rtorrentBool'],
      \ 'method.insert.string': [s:arg_method_name, s:arg_string],
      \ 'method\.insert\.\%(\%(s_\)\?c_\)\?simple': [s:arg_method_name, s:arg_string_cmd],
      \ 'method.set_key':       [s:arg_method_name, s:arg_string, s:arg_string_cmd],
      \ 'method.redirect':      [s:arg_method_name, s:arg_method_name],
      \ }, #{group: ''})

syn keyword rtorrentCmds_method contained containedin=rtorrentMethodName
      \ method.insert.list
      \ method.erase
      \ method.get
      \ method.set
      \ method.has_key
      \ method.list_keys

" session.*                                                               {{{2
syn keyword rtorrentCmds_session contained containedin=rtorrentMethodName
      \ session.name
      \ session.on_completion
      \ session.path
      \ session.path.set
      \ session.save
      \ session.use_lock

" t.*                                                                     {{{2
syn keyword rtorrentCmds_t contained containedin=rtorrentMethodName
      \ t.multicall

" view.*                                                                  {{{2

" "view.filter_on = STRING[, STRING[, ...]"
call s:mkCommands({
      \ 'view.filter': [s:arg_string, s:arg_string_cmd],
      \})

syn keyword rtorrentCmds_view contained containedin=rtorrentMethodName
      \ view.add
      \ view.filter_on
      \ view.sort
      \ view.sort_current
      \ view.sort_new

" pyro.* (rtorrent-ps/pyroscpe only)                                      {{{2

call s:mkCommands({
      \ 'pyro.bind_key': [ s:arg_string, s:arg_string_key, s:arg_string_cmd ],
      \ }, #{nameGroup: v:none})

" User configuration (optional)                                           {{{2
if exists('g:rtorrent_syntax_commands')
  call s:mkCommands(g:rtorrent_syntax_commands)
endif

" Syntax misc.                                                            {{{1

syn foldlevel minimum

" :syn iskeyword                                                          {{{2
" Include "." in keywords
syn iskeyword @,48-57,192-255,_,.

" :syntax sync                                                            {{{2

" sync point at the beginning of lines that begin a statement or are empty
" sync at top-level statements only, for correct nested highlights
syntax sync match  rtorrentSyncTOP grouphere rtorrentStatement +\%(\\\n\)\@2<!\_^\ze\h+
syntax sync region rtorrentSyncTOP start=+\_^\h+ skip=+\\\n+ end=+\\\@<!\_$+

" sync point at the beginning of comment lines
syntax sync match  rtorrentSyncTOP grouphere rtorrentComment +\%(\\\n\)\@2<!\_^\s*#+
syntax sync match  rtorrentSyncTOP grouphere NONE +^#.*\_$\%(\n[^#]\|\%$\)\@=+
syntax sync match  rtorrentSyncTOP grouphere NONE +\_^\_$+

syntax sync linecont +\\\_$+

" Highlight groups                                                        {{{1
" Comments:                                                               {{{2
hi def link rtorrentTodo             Todo
hi def link rtorrentComment          Comment

" Primitives:                                                             {{{2
hi def link rtorrentBool             Boolean
hi def link rtorrentNumber           Number
hi def link rtorrentSize             Constant
hi def link rtorrentUnit             Type
hi def link rtorrentCtrlChar         SpecialChar
hi def link rtorrentOctalKey         Special
hi def link rtorrentTimeDays         Type
hi def link rtorrentTimeHours        Constant
hi def link rtorrentTimeMinutes      Constant
hi def link rtorrentTimeSeconds      Constant
hi def link rtorrentType             Type

" Strings:                                                                {{{2
hi def link rtorrentString1  String
hi def link rtorrentString2  Underlined
hi def      rtorrentString3  ctermfg=5   guifg=#d33682 cterm=undercurl

call s:defaultNestedHL('rtorrentString', 4, g:rtorrent_syntax_nested_strings)

hi def link rtorrentStringKey  Character
hi def link rtorrentBareString rtorrentString1

" PC Curly Braces:                                                        {{{2
hi def rtorrentPCDelimiter1  ctermfg=135 guifg=#71A100 gui=bold cterm=bold
hi def rtorrentPCDelimiter2  ctermfg=133 guifg=#437E00 gui=bold cterm=bold

call s:defaultNestedHL('rtorrentPCDelimiter', 3, g:rtorrent_syntax_nested_braces)

" PP Single Parentheses:                                                  {{{2
hi def rtorrentPPDelimiter1  ctermfg=167 guifg=#E61052
hi def rtorrentPPDelimiter2  ctermfg=4   guifg=#B86B00 gui=bold cterm=bold
hi def rtorrentPPDelimiter3  ctermfg=165 guifg=#4544C9 gui=bold cterm=bold
hi def rtorrentPPDelimiter4  ctermfg=5   guifg=#B87E00 gui=bold cterm=bold

call s:defaultNestedHL('rtorrentPPDelimiter', 5, g:rtorrent_syntax_nested_parens)

" DP Double Parentheses:                                                  {{{2
hi def rtorrentPDDelimiter1  ctermfg=5   guifg=#B87E00 gui=bold cterm=bold
hi def rtorrentPDDelimiter2  ctermfg=165 guifg=#C82410 gui=bold cterm=bold
hi def rtorrentPDDelimiter3  ctermfg=133 guifg=#437E00 gui=bold cterm=bold
hi def rtorrentPDDelimiter4  ctermfg=160 guifg=#C21039

call s:defaultNestedHL('rtorrentPDDelimiter', 5, g:rtorrent_syntax_nested_dparens)

" PF Function Lists:                                                      {{{2
hi def rtorrentPFDelimiter1  ctermfg=167 guifg=#9600D6 gui=bold cterm=bold
hi def rtorrentPFDelimiter2  ctermfg=162 guifg=#82357E gui=bold cterm=bold

call s:defaultNestedHL('rtorrentPFDelimiter', 3, g:rtorrent_syntax_nested_flist)

"hi def rtorrentPPDelimiter3  ctermfg=6   guifg=#B85700 gui=bold cterm=bold
"hi def rtorrentPFDelimiter1  ctermfg=5   guifg=#B87E00 gui=bold cterm=bold
"hi def rtorrentPFDelimiter2  ctermfg=4   guifg=#B86B00 gui=bold cterm=bold
"hi def rtorrentPFDelimiter3  ctermfg=6   guifg=#B85700 gui=bold cterm=bold
"hi def rtorrentPFDelimiter4  ctermfg=5   guifg=#B84200 gui=bold cterm=bold
"hi def rtorrentPFDelimiter5  ctermfg=4   guifg=#B82C00 gui=bold cterm=bold
"hi def rtorrentPDDelimiter1  ctermfg=165 guifg=#C82410 gui=bold cterm=bold
"hi def rtorrentPPDelimiter1  ctermfg=167 guifg=#E61052
"hi def rtorrentPDDelimiter2  ctermfg=135 guifg=#71A100 gui=bold cterm=bold
"hi def rtorrentPFDelimiter1  ctermfg=103 guifg=#2aa198 gui=bold cterm=bold
"hi def rtorrentPPDelimiter1  ctermfg=105 guifg=#0095CA gui=bold cterm=bold
"hi def rtorrentPPDelimiter2  ctermfg=103 guifg=#2aa198 gui=bold cterm=bold
"hi def rtorrentPPDelimiter3  ctermfg=167 guifg=#9600D6 gui=bold cterm=bold
"hi def rtorrentPDDelimiter4  ctermfg=162 guifg=#82357E gui=bold cterm=bold
"hi def rtorrentPPDelimiter4  ctermfg=165 guifg=#4544C9 gui=bold cterm=bold
"hi def rtorrentPPDelimiter5  ctermfg=165 guifg=#0800D6 gui=bold cterm=bold

" Delimiters:                                                             {{{2
hi def link rtorrentDelimiter        Delimiter
hi def link rtorrentContinue         rtorrentDelimiter
hi def link rtorrentEq               Operator
hi def link rtorrentDollar           PreProc
hi def link rtorrentEscapeChar       SpecialChar
hi def link rtorrentTypeDelimiter    Operator

" Commands:                                                               {{{2
hi def link rtorrentDot Operator
hi def link rtorrentMethodScope Type
hi def link rtorrentMethodNameArg      Identifier
"hi def link rtorrentCmds_ANY           Identifier
hi def link rtorrentCmds_builtin       Keyword
hi def link rtorrentCmds_argument      PreProc
hi def link rtorrentCmds_math          rtorrentCmds_builtin
hi def link rtorrentCmds_string        rtorrentCmds_builtin
hi def link rtorrentCmds_execute       rtorrentCmds_builtin
hi def link rtorrentCmds_system        rtorrentCmds_ANY
hi def link rtorrentCmds_method        rtorrentCmds_ANY
hi def link rtorrentCmds_log           rtorrentCmds_ANY
hi def link rtorrentCmds_session       rtorrentCmds_ANY
hi def link rtorrentCmds_d             rtorrentCmds_ANY
hi def link rtorrentCmds_f             rtorrentCmds_ANY
hi def link rtorrentCmds_p             rtorrentCmds_ANY
hi def link rtorrentCmds_t             rtorrentCmds_ANY
hi def link rtorrentCmds_view          rtorrentCmds_ANY

" OUTRO                                                                   {{{1
let b:current_syntax = 'rtorrent'
let &cpoptions = s:cpo_save
unlet s:cpo_save
