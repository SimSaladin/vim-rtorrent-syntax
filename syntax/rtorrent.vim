" ==============================================================================
" Vim syntax file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" Notes                                                                   {{{1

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
" g:rtorrent_syntax_nested_strings  3  \"....\"
" g:rtorrent_syntax_nested_parens   4  (...)
" g:rtorrent_syntax_nested_dparens  3  ((...))
" g:rtorrent_syntax_nested_braces   2  {...}
" g:rtorrent_syntax_nested_flist    2  {(...)}
"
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
"
"
" g:rtorrent_syntax_commands
"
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

let s:state = rtorrent#init_syn_state()

syn foldlevel minimum

" Include "." in keywords
syn iskeyword @,48-57,192-255,_,.

" Helpers                                                                 {{{1
function! s:mkNestedParens(namebase, args = {}) abort                    "{{{
  " @param args.start      pattern
  " @param args.end        pattern
  " @param args.limit      number (1)
  " @param args.contains   string | list[string] | (lvl:number -> (list[string] | string))
  " @param args.matchgroup string | (lvl:number -> string)
  " @param args.options    string | list[string]
  " @param args.namebase   string ('')
  let type     = get(a:args, 'type')
  let limit    = get(a:args, 'limit', 1)
  let start    = get(a:args, 'start')
  let end      = get(a:args, 'end')
  let namebase = a:namebase .. type
  let options  = rtorrent#GetProp({}, a:args, 'options', []) + ['contained', 'keepend', 'extend', 'fold']
  for nest in rtorrent#nestrange(type, v:true)
    let lvl        = get(nest, type, 1)
    let group      = rtorrent#nested(nest, namebase)
    let matchgroup = rtorrent#GetProp(lvl, a:args, 'matchgroup', namebase .. 'Delimiter' .. lvl)
    let contains   = rtorrent#GetProp(lvl, a:args, 'contains', []) + (limit > 1 ? [namebase] : [])
    let patterns  = ['matchgroup=' .. matchgroup]
    let patterns += ['start="' .. '\%(\\[^\\"[:space:]]*\|[^,=({[:space:]]\)\@<!' .. start .. '"']
    let patterns += ['end="' .. end .. '"']
    let patterns += ['end="\\\@1<!\_$"']
    execute 'syn region' group join(options, ' ')
          \ 'contains=' .. join(rtorrent#nestedGroups(nest->extend({type: lvl + 1}), contains), ',')
          \ join(patterns, ' ')
  endfor
endfunction"}}}
function! s:mkNestedStrings(base, args = {}) abort                       "{{{
  " @param args.limit      number (1)
  " @param args.matchgroup string | (level:number -> string)
  " @param args.contains   list[string] | (level:number -> list[string])
  " @param args.options
  let limit = get(a:args, 'limit', 1)
  let opts  = get(a:args, 'options', [])
  for nest in rtorrent#nestrange([], v:true)
    let lvl        = get(nest, 'S')
    let group      = rtorrent#nested(nest, a:base)
    let nestInner  = nest->extend(#{S: lvl + 1})
    let matchgroup = rtorrent#GetProp(lvl, a:args, 'matchgroup', '')
    let contains   = rtorrent#GetProp(lvl, a:args, 'contains', [])
    let delim      = s:GetStringDelimPat('"', lvl)

    " Alternative end patterns: EOF without line-continuation,
    " outer string(s) end (no closing delimiter)
    let patterns = ['matchgroup=NONE end=+\\\@1<!\_$+']
    let patterns += range(2, lvl)->map({_, j -> 'end=+'.. s:GetStringDelimPat('"', j - 1) ..'+me=s-1' })
    let patterns += ['matchgroup=' .. matchgroup, 'start=+'..delim..'+', 'end=+'..delim..'+' ]

    execute 'syn region' group join(opts, ' ') join(patterns, ' ')
          \ 'contains=' .. join(rtorrent#nestedGroups(nestInner, contains), ',')

    exe 'hi def link' group a:base .. lvl
    if matchgroup !=# a:base .. lvl
      execute 'hi def link' matchgroup a:base .. lvl
    endif
  endfor
endfunction"}}}
function! s:createNestedStrings(name, limit, Func) abort                 "{{{
  let esc = 0
  for lvl in range(1, a:limit)
    let esc = (esc * 2) + 1
    let name = rtorrent#nested(#{S: lvl}, a:name)
    call call(a:Func, [lvl, name, esc])
  endfor
endfunction "}}}
function! s:mkEscapeChar(name, limit) abort                              "{{{
  let esc = 0
  for lvl in range(1, a:limit)
    let esc = (esc * 2) + 1
    let name = rtorrent#nested(#{S: lvl}, a:name)
    exe 'syn match' name 'contained' '"\%(\%(\_^\|[^\\]\)\%('.. s:escN(esc+1) ..'\)*\)\@<=' .. s:escN(esc) .. '."'
    exe 'hi def link' name a:name .. lvl
    exe 'hi def link' a:name .. lvl a:name
  endfor
endfunction "}}}
function! s:GetStringDelimPat(char, depth) abort                         "{{{
  let esc = 0
  for i in range(1, a:depth - 1)
    let esc = (esc * 2) + 1
  endfor
  return '\%(\%(\_^\|[^\\]\)\%('.. s:escN((esc+1)*2) ..'\)*\)\@<=' .. s:escN(esc) .. a:char
endfunction"}}}
function! s:escN(n) abort                                                "{{{
  return a:n <= 0 ? '' : a:n == 1 ? '\\' : '\\\{'.. a:n ..'}'
endfunction "}}}
function! s:defaultNestedHL(prefix, start, end) abort                    "{{{
  " Rotate nested delimiter colors
  for i in range(a:start, max([a:start - 1, a:end]))
    exe 'hi def link' a:prefix .. i a:prefix .. i % a:start + 1
  endfor
endfunction "}}}
function! s:mkCommandsSyntax(st) abort                                   "{{{
  let known = a:st.known_method_names
  exe 'syn keyword rtorrentMethodKnownName contained containedin=rtorrentMethodName' join(known, ' ')
  for cmd in a:st.cmd_defs
    call s:mkCommand(cmd.id, cmd)
  endfor
endfunction "}}}
function! s:mkCommand(id, opts) abort                                    "{{{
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
  let nameGroup = get(a:opts, 'nameGroup', get(a:opts, 'group', ''))
  let args      = get(a:opts, 'args', [])
  let pattern   = get(a:opts, 'pattern', a:id)
  let regex     = get(a:opts, 'regex', pattern =~# '[^[:alnum:]_.]' ? v:true : v:false)
  let pattern   = regex ? ('\%(' .. pattern .. '\)') : escape(pattern, '.')
  " Add syntax item for the command name
  "if !empty(nameGroup)
  "  if !regex
  "    exe 'syn keyword rtorrentCmds_' .. nameGroup 'contained containedin=rtorrentMethodName' a:id
  "  else
  "    exe 'syn match   rtorrentCmds_' .. nameGroup 'contained containedin=rtorrentMethodName' '"\<' .. pattern .. '\>"' 'display'
  "  endif
  "endif
  for nest in rtorrent#nestrange()
    let group     = rtorrent#nested(nest)
    let nextgroup = s:mkArgs(args, nest)
    let common = 'contained transparent skipwhite nextgroup=' .. nextgroup
    " cmd = ...
    exe 'syn match' group..'Command'                           '/'..pattern..'\s*=\%(\s*\\\n\)*/'             'contains=@rtorrentMethodBeginList' common
    " (cmd, ...
    exe 'syn match' group..'CommandComma'  '/\%(\%([,]\)\s*\)\@<!'..pattern..'\%(\s\|\\\n\)*,\%(\s\|\\\n\)*/' 'contains=@rtorrentMethodBeginList' common
    " $cmd=
    exe 'syn match' group..'DollarCommand'            '/\\\@1<!\$'..pattern..'\s*=\%(\s*\\\n\)*/'             'contains=@rtorrentMethodDollarList' common
  endfor
endfunction"}}}
function! s:mkArgs(args, nest = {}) abort                                "{{{
  let neststr = rtorrent#nested(a:nest)
  let args = []
  for x in a:args
    let opts = type(x) == v:t_string ? #{contains:[x]} : type(x) == v:t_list ? #{contains: x} : x
    let opts['contains'] = (get(opts, 'contains', get(s:state, 'arg_contains_default')) + get(s:state, 'arg_contains'))->sort()->uniq()
    let args += [opts]
  endfor
  " Cached
  let res = rtorrent#lookupArgCache(neststr, args)
  if !empty(res)
    return res
  endif
  " New
  return s:mkArg(neststr, a:nest, args[0], args[1:])
endfunction "}}}
function! s:mkArg(neststr, nest={}, opts={}, next=[]) abort              "{{{
  " @param opts.repeat bool
  " @param opts.contains list[string]
  " @param opts.nextgroup list[string] []
  " @param opts.options    list[string] ([])
  let repeat    = get(a:opts, 'repeat', v:false)
  let contains  = get(a:opts, 'contains', [])
  let options   = get(a:opts, 'options', [])

  let name = rtorrent#lookupArgCache(a:neststr, [a:opts] + a:next)
  if !empty(name)
    return name
  endif

  let name = rtorrent#putArgCache(a:neststr, ([a:opts] + a:next))

  let nextgroup = repeat ? [name] : rtorrent#GetProp({}, a:opts, 'nextgroup',
        \ !empty(a:next) ? [s:mkArg(a:neststr, a:nest, a:next[0], a:next[1:])] : [])

  let nextgroup += ['rtorrentCommaEnd']

  let patterns = []
  if get(a:nest, 'C', 1) <= 1
    let patterns += ['matchgroup=rtorrentDelimiter', 'start=+,+']
  endif
  let patterns += [
        \ 'matchgroup=NONE',
        \ 'start=+[^,[:space:][:cntrl:]]+rs=s-1',
        \ 'end=+,+ end=+\_$+ end=+\ze,+',
        \ 'matchgroup=rtorrentDelimiter',
        \ 'end=+\%(\s\|\\\n\)*\%(\\\)\@<![)};]+me=e-1',
        \ 'end=+\%(\s\|\\\n\)*,\%(\s\|\\\n\)*+',
        \]
  execute 'syn region' name 'contained transparent keepend skipwhite'
        \ join(options, ' ')
        \ join(patterns, ' ')
        \ !empty(contains) ? 'contains=' .. join(rtorrent#nestedGroups(a:nest, contains), ',') : ''
        \ 'nextgroup=' .. join(rtorrent#nestedGroups(a:nest, nextgroup), ',')
  return name
endfunction"}}}

" Simple values                                                           {{{1
syn cluster rtorrentLiteral contains=rtorrentBool,rtorrentNumber,rtorrentSize,rtorrentCtrlChar
syn keyword rtorrentBool true false yes no on off enable disable contained
syn match   rtorrentNumber   "-\?\<\d\+\%(\.\d\+\)\?\>"   contained display
syn match   rtorrentSize     "\c\<\d\+[KMG]\?\>"          contained contains=rtorrentUnit display
syn match   rtorrentUnit     "\a\+"                       contained display
" CtrlChar: Control character (e.g. Ctrl+KEY): "^Q", "^A".
syn match   rtorrentCtrlChar +\^[\x21-\x2b\x2d-\x3a\x3c-\x5b\x5d-\x7e]+ contained display
" OctalKey: 4-digit octal used to refer to special keys E.g. "5424"
syn match   rtorrentOctalKey +\<\o\{4}\>+ contained display
" Time: time specification e.g. "hh:mm[:ss]".
" ...as recognized by (at least) "schedule="
" Interval: time interval e.g. "[dd:]hh:mm[:ss]".
syn match rtorrentTime        +\<\d\+\%(:\d\+\)\{1,2}\>+ contained contains=rtorrentTimeHours transparent display
syn match rtorrentTimeDays    +\d\+:+ contained contains=rtorrentTypeDelimiter nextgroup=rtorrentTimeHours   display
syn match rtorrentTimeHours   +\d\+:+ contained contains=rtorrentTypeDelimiter nextgroup=rtorrentTimeMinutes display
syn match rtorrentTimeMinutes +\d\++  contained display
syn match rtorrentTimeMinutes +\d\+:+ contained contains=rtorrentTypeDelimiter nextgroup=rtorrentTimeSeconds display
syn match rtorrentTimeSeconds +\d\++  contained display
syn match rtorrentInterval    +\<\d\+\%(:\d\+\)\{1,2}\>+ contained contains=rtorrentTimeHours transparent display
syn match rtorrentInterval    +\<\d\+\%(:\d\+\)\{3}\>+   contained contains=rtorrentTimeDays  transparent display

" Highlights                                                              {{{2
hi def link rtorrentBool             Boolean
hi def link rtorrentNumber           Number
hi def link rtorrentSize             Constant
hi def link rtorrentUnit             Type
hi def link rtorrentOctalKey         Special
hi def link rtorrentCtrlChar         SpecialChar
hi def link rtorrentTimeDays         Type
hi def link rtorrentTimeHours        Constant
hi def link rtorrentTimeMinutes      Constant
hi def link rtorrentTimeSeconds      Constant

" Strings                                                                 {{{1
" EscapeChar: escaped character inside string literal                     {{{2
" important to define before nested string patterns
call s:mkEscapeChar('rtorrentEscapeChar',  s:state.nested.S)

" StringKey: keyboard key as a string                                     {{{2
" XXX: does not account for string nesting
syn region  rtorrentStringKey matchgroup=rtorrentStringDelimiter1 start=+"+ skip=+\\\@<!\\"+ end=+"+ contained contains=rtorrentCtrlChar,rtorrentOctalKey,rtorrentS1EscapeChar display oneline
syn match   rtorrentStringKey +[!\x23-\x27)*+\x2d-\x3a\x3c-\x5b\x5d-\x7a|}~]\++                      contained contains=rtorrentCtrlChar,rtorrentOctalKey display

" BareString: Strings that are not surrounded by quote delimiters.        {{{2
"
" Treated as a string implicitly.
"
" NOTE really should not match beginning whitespace! overrides method calls
" otherwise.
call s:createNestedStrings('rtorrentBareString', s:state.nested.S,
      \ {lvl, name, esc -> execute(join([
      \ 'syn match ' .. name .. ' ' ..
      \ '+\%([\\"[:alnum:]]\)\@1<!\%([^",{([:cntrl:][:space:]]\)\@=\%([^\\,[:cntrl:][:space:]]\|' .. s:escN(esc) .. '.\)\++' ..
      \ ' contained contains=rtorrentS' .. lvl .. 'EscapeChar,rtorrentCtrlChar',
      \ 'hi def link ' .. name .. ' rtorrentString' .. lvl
      \ ], ' | '))})

" String: Strings (nested) that do not contain commands                   {{{2
call s:mkNestedStrings('rtorrentString', #{
      \ limit: s:state.nested.S,
      \ options: ['contained keepend extend fold'],
      \ matchgroup: {_, lvl -> 'rtorrentStringDelimiter' .. lvl},
      \ contains: {_, lvl -> [
      \   '@Spell',
      \   'rtorrentContinue',
      \   'rtorrentS' .. lvl .. 'EscapeChar',
      \   'rtorrentString',
      \   'rtorrentDollarCommand',
      \ ]},
      \})

" StringEval: Strings (nested) that contain statements                    {{{2
call s:mkNestedStrings('rtorrentStringEval', #{
      \ limit: s:state.nested.S,
      \ options: ['contained keepend extend fold', 'transparent'],
      \ matchgroup: {_, lvl -> 'rtorrentStringDelimiter' .. lvl},
      \ contains: { _, lvl -> [
      \   '@rtorrentArgumentList',
      \   '@rtorrentObjectList',
      \   '@rtorrentLiteral',
      \   'rtorrentCommand',
      \ ] + (lvl < s:state.nested.S ? ['rtorrentString'] : []) },
      \})

" Highlight                                                               {{{2

hi def link rtorrentEscapeChar StringDelimiter
hi def link rtorrentStringKey  Character
hi def link rtorrentBareString rtorrentString1
hi def link rtorrentString1    String
hi def link rtorrentString2    Underlined
hi def      rtorrentString3    ctermfg=5   guifg=#d33682 cterm=undercurl

call s:defaultNestedHL('rtorrentString', 4, s:state.nested.S)

" Braces & Parentheses                                                    {{{1

let s:objects_lists_src = [
      \ 'rtorrentContinue',
      \ 'rtorrentDelimiter',
      \ 'rtorrentPP',
      \ 'rtorrentPD',
      \ 'rtorrentPF',
      \ 'rtorrentPC',
      \ ]

let s:arg_contains = [
      \ 'rtorrentEscapeChar',
      \ 'rtorrentPP',
      \ 'rtorrentPD',
      \ 'rtorrentPF',
      \ 'rtorrentPC',
      \ 'rtorrentDollarCommand',
      \ ]

" @rtorrentObjectList
for nest in rtorrent#nestrange()
  exe 'syn cluster' rtorrent#nested(nest, 'rtorrentObjectList') 'contains=' .. join(rtorrent#nestedGroups(nest, s:objects_lists_src),',')

  " @rtorrentArgumentList
  exe 'syn cluster' rtorrent#nested(nest, 'rtorrentArgumentList') 'contains=' .. join(rtorrent#nestedGroups(nest, s:arg_contains), ',')
endfor

" PC: Curly braces i.e. command lists. "{ ... }                          "{{{1
call s:mkNestedParens('rtorrentP', #{
      \ type: 'C',
      \ limit: s:state.nested.C,
      \ contains: ['@rtorrentObjectList', 'rtorrentCommand', 'rtorrentString', 'rtorrentBareString'],
      \ start: '{',
      \ end: '}',
      \})

" PP: single parentheses; command eval "( <cmd>[, <arg>...] )".           {{{1
call s:mkNestedParens('rtorrentP', #{
      \ type: 'P',
      \ limit: s:state.nested.P,
      \ contains: ['@rtorrentObjectList', 'rtorrentCommandComma'],
      \ start: '(',
      \ end: ')',
      \})

" PF: Wrapped function lists; multi-layered "{( ... )}".                  {{{1
" The lookahead in start= is to avoid matching (some instances of) "{(...), ...}"
" ie. parentheses '()' nested inside braces '{}'
call s:mkNestedParens('rtorrentP', #{
      \ type: 'F',
      \ limit: s:state.nested.F,
      \ contains: ['@rtorrentObjectList', 'rtorrentCommandComma'],
      \ start: '{(' .. '\%(\%([^{()}]*\)\{-})\%([^}]\|\_$\)\)\@!',
      \ end: ')}',
      \})

" PD: Double parens; deferred command: "((<command>[, <args>...]))".      {{{1
call s:mkNestedParens('rtorrentP', #{
      \ type: 'D',
      \ limit: s:state.nested.D,
      \ contains: ['@rtorrentObjectList', 'rtorrentCommandComma'],
      \ start: '((' .. '\%([^()]\{-})\%([^)]\|\_$\)\)\@!',
      \ end: '))',
      \})

" PC Curly Braces:                                                        {{{2
hi def rtorrentPCDelimiter1  ctermfg=135 guifg=#71A100 gui=bold cterm=bold
hi def rtorrentPCDelimiter2  ctermfg=133 guifg=#437E00 gui=bold cterm=bold
call s:defaultNestedHL('rtorrentPCDelimiter', 3, s:state.nested.C)

" PP Single Parentheses:                                                  {{{2
hi def rtorrentPPDelimiter1  ctermfg=167 guifg=#E61052
hi def rtorrentPPDelimiter2  ctermfg=4   guifg=#B86B00 gui=bold cterm=bold
hi def rtorrentPPDelimiter3  ctermfg=165 guifg=#4544C9 gui=bold cterm=bold
hi def rtorrentPPDelimiter4  ctermfg=5   guifg=#B87E00 gui=bold cterm=bold
call s:defaultNestedHL('rtorrentPPDelimiter', 5, s:state.nested.P)

" DP Double Parentheses:                                                  {{{2
hi def rtorrentPDDelimiter1  ctermfg=5   guifg=#B87E00 gui=bold cterm=bold
hi def rtorrentPDDelimiter2  ctermfg=165 guifg=#C82410 gui=bold cterm=bold
hi def rtorrentPDDelimiter3  ctermfg=133 guifg=#437E00 gui=bold cterm=bold
hi def rtorrentPDDelimiter4  ctermfg=160 guifg=#C21039
call s:defaultNestedHL('rtorrentPDDelimiter', 5, s:state.nested.D)

" PF Function Lists:                                                      {{{2
hi def rtorrentPFDelimiter1  ctermfg=167 guifg=#9600D6 gui=bold cterm=bold
hi def rtorrentPFDelimiter2  ctermfg=162 guifg=#82357E gui=bold cterm=bold
call s:defaultNestedHL('rtorrentPFDelimiter', 3, s:state.nested.F)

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


" Commands                                                                {{{1

" Statement: Transparent syntax item for one top-level statement
" E.g.  "foo = bar\..."
syn region  rtorrentStatement start=+\_^[a-zA-Z_]+ skip=+\\\n+ end=+\_$+ contains=rtorrentS1Command,@NoSpell keepend transparent fold

syn cluster rtorrentMethodBeginList  contains=rtorrentContinue,rtorrentMethodName,rtorrentEq,rtorrentDollar,rtorrentDelimiter
syn cluster rtorrentMethodDollarList contains=rtorrentContinue,rtorrentDollarMethod
syn match   rtorrentDollarMethod +\$\h\k*\s*=+ contained contains=rtorrentEq

" CommandComma: Commands in parentheses with zero arguments (cmd)         {{{2
for nest in rtorrent#nestrange()
  exe 'syn match' rtorrent#nested(nest, 'rtorrentCommandComma') '/\h\k*\%(\s\|\\\n\)*\ze\%()\|\_$\)/'
        \ 'contained transparent contains=@rtorrentMethodBeginList display'
endfor

" CommaEnd:                                                               {{{2
" Match a comma at the end of the line in e.g. "bind.key = ctrl,x,"
syn match rtorrentCommaEnd +\s*,\_$+ contained

" MethodName: Name of the method in a function call                       {{{2
syn match rtorrentMethodName  +\h\k*+   contained display contains=rtorrentMethodScope
syn match rtorrentMethodScope +\h\k*\.+ contained display contains=rtorrentDot
syn match rtorrentDot         +\.+      contained display

" MethodNameArg: When is an argument for e.g. method.set                  {{{2
syn match rtorrentMethodNameArg +\h\k*+   contained display
syn match rtorrentMethodNameArg +"\h\k*"+ contained display

" Type: Types used in e.g. method.insert=                                 {{{2
" "simple", "string", "static", etc.
syn keyword rtorrentType simple string const private value multi rlookup static contained nextgroup=rtorrentTypeDelimiter skipwhite
syn match   rtorrentTypeDelimiter "[-:|]" contained display

syn keyword rtorrentCmds_argument contained containedin=rtorrentMethodName
      \ argument.0 argument.1 argument.2 argument.3

" Create syntax rules for commands                                        {{{2
call rtorrent#methods#load()
call rtorrent#add_methods({}, rtorrent#GetConfigCommands())
call s:mkCommandsSyntax(rtorrent#_get_state())

" Related highlights                                                      {{{2

hi def link rtorrentDollarMethod Special
hi def link rtorrentMethodKnownName    Keyword
hi def link rtorrentCmds_builtin       Keyword
hi def link rtorrentCmds_argument PreProc
hi def link rtorrentMethodNameArg      Identifier
hi def link rtorrentType             Type
hi def link rtorrentTypeDelimiter    Operator
hi def link rtorrentCommaEnd rtorrentDelimiter
hi def link rtorrentMethodScope        Type
hi def link rtorrentDot                Operator

" Operators & Delimiters                                                  {{{1
" These should be defined fairly late for sufficient priority
syn match rtorrentEq             "="     contained display
syn match rtorrentDollar         "\$"    contained display
syn match rtorrentContinue       "\\\n"  contained
syn match rtorrentDelimiter      "[,;]"  contained display

hi def link rtorrentContinue         rtorrentDelimiter
hi def link rtorrentDelimiter        Delimiter
hi def link rtorrentEq               Operator
hi def link rtorrentDollar           PreProc

" Comments                                                                {{{1
syn region rtorrentComment start=+\%(\\\n\)\@2<!\_^\s*#+ skip=+\n\s*#+ end=+\_$+ keepend fold contains=@Spell,rtorrentTodo
syn keyword rtorrentTodo FIXME NOTE TODO XXX contained
hi def link rtorrentComment          Comment
hi def link rtorrentTodo             Todo

" Syntax syncing                                                          {{{1

syntax sync linecont +\\\_$+

" sync point at the beginning of lines that begin a statement or are empty
" sync at top-level statements only, for correct nested highlights
syntax sync match  rtorrentSyncTOP grouphere rtorrentStatement +\%(\\\n\)\@2<!\_^\ze\h+
syntax sync region rtorrentSyncTOP start=+\_^\h+ skip=+\\\n+ end=+\\\@<!\_$+

" sync point at the beginning of comment lines
syntax sync match  rtorrentSyncTOP grouphere rtorrentComment +\%(\\\n\)\@2<!\_^\s*#+
syntax sync match  rtorrentSyncTOP grouphere NONE +^#.*\_$\%(\n[^#]\|\%$\)\@=+
syntax sync match  rtorrentSyncTOP grouphere NONE +\_^\_$+

" OUTRO                                                                   {{{1
let b:current_syntax = 'rtorrent'
let &cpoptions = s:cpo_save
unlet s:cpo_save
