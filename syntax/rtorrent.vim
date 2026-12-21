" ==============================================================================
" Vim syntax file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" ==============================================================================
scriptencoding utf-8
" Check for existing syntax                                               {{{1
if exists('b:current_syntax')
  finish
endif
" Reset and save compatible                                               {{{1
let s:cpo_save = &cpoptions
set cpoptions&vim
"}}}1
" Configure the syntax foldmethod                                         {{{1
syn foldlevel minimum

" Define keyword characters for syntax                                    {{{1

" Include "." in keywords
syn iskeyword @,48-57,192-255,_,.

" Load plugin settings                                                    {{{1

" TODO remove, for debugging....
let g:rtorrent#syntax_nested_strings = 3 " 3
let g:rtorrent#syntax_nested_parens  = 4 " 4
let g:rtorrent#syntax_nested_dparens = 3 " 3
let g:rtorrent#syntax_nested_braces  = 2 " 2
let g:rtorrent#syntax_nested_flist   = 2 " 2
let g:folding_parens  = 1
let g:folding_strings = 0

let s:state = rtorrent#init_syn_state()

" Groups that have variants for different nested levels, e.g. rtorrentCommand -> rtorrentS1Command
let s:state['nested_groups'] = join([
      \ 'ArgumentList',
      \ 'Command\%(\|Eq\|DollarEq\)',
      \ 'DollarCommand',
      \], '\|')

let s:state['nested_groups_string_only'] = join([
      \ 'ObjectList',
      \ 'P[PDFC]',
      \ 'String\%(\|Eval\|Bare\)',
      \ 'EscapeChar',
      \], '\|')

" Booleans                                                                {{{1

syn keyword rtorrentBool     contained true false yes no on off enable disable

" Numbers                                                                 {{{1
syn match   rtorrentNumber   display contained "-\?\<\d\+\%(\.\d\+\)\?"
syn match   rtorrentSize     display contained "\c\<\d\+[KMG]\>" contains=rtorrentUnit
syn match   rtorrentUnit     display contained "\a\+"

" CtrlChar: Control character (e.g. Ctrl+KEY): "^Q", "^A".
syn match   rtorrentCtrlChar display contained +\^[\x21-\x2b\x2d-\x3a\x3c-\x5b\x5d-\x7e]+

" OctalKey: 4-digit octal used to refer to special keys E.g. "5424"
syn match   rtorrentOctalKey display contained +\<\o\{4}\>+

" Time & intervals                                                        {{{1
" Time specification e.g. "hh:mm[:ss]".
" time interval e.g. "[dd:]hh:mm[:ss]".
" ...as recognized by (at least) "schedule="
syn match rtorrentTime          display contained transparent +\<\d\+:\d\+\>+             contains=rtorrentTimeHours
syn match rtorrentTime          display contained transparent +\<\d\+:\d\+:\d\+\>+        contains=rtorrentTimeHours
syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+\>+             contains=rtorrentTimeHours
syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+:\d\+\>+        contains=rtorrentTimeHours
syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+:\d\+\>:\d\+\>+ contains=rtorrentTimeDays

syn match rtorrentTimeSeconds   display contained +\d\++
syn match rtorrentTimeMinutes   display contained +\d\++
syn match rtorrentTimeMinutes   display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeSeconds
syn match rtorrentTimeHours     display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeMinutes
syn match rtorrentTimeDays      display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeHours

syn match rtorrentTimeDelimiter display contained +:+

" Literals (cluster)                                                      {{{1

syn cluster rtorrentLiteral contains=rtorrentBool,rtorrentNumber,rtorrentSize,rtorrentCtrlChar

" Utility commands (temporary)                                            {{{1
"
" highlight in vim: syn keyword vimSyntax SynNested skipwhite nextgroup=vimSyntax
"
com! -nargs=* SynNested  call s:run_nested(<q-args>)

com! -nargs=* SynNestedS call s:run_nested_string(<q-args>)

function! s:run_nested(args) abort                                       "{{{
  let [_0, syncmd, group, tail; _] = matchlist(a:args, '^\(.\{-}\) \(rtorrent\S*\) \(.*\)')
  let opts = []
  let mopts = {}
  for opt in tail->split(' ')
    if opt =~# '^\(contains\|nextgroup\|add\|remove\)='
      let [_, k, v; _] = matchlist(opt, '^\(\S\{-}\)=\(.*\)')
      let mopts[k] = get(mopts, k, []) + v->split(',')
    else
      let opts += [opt]
    endif
  endfor
  for nest in rtorrent#nestrange()
    exe syncmd rtorrent#nested(nest, group) join(rtorrent#nested_template(nest, opts), ' ')
          \ mopts->items()->map({_0, x -> $'{x[0]}={join(rtorrent#nestedGroups(nest, x[1]), ',')}'})->join(' ')
  endfor
endfunction"}}}
function! s:run_nested_string(args) abort                                "{{{
  for nest in rtorrent#nestrange('S')
    let subs = #{
          \ SLEVEL:    nest.S,
          \ NEXTLEVEL: nest.S + 1,
          \ DELIM:     s:escN((1<<(nest.S-1))-1) .. '"',
          \ CHARESC:   $'{s:escN((1<<nest.S)-1)}.',
          \}
    let cmd = a:args
    for [k, v] in subs->items()
      let cmd = substitute(cmd, '{' .. k .. '}', escape(v, '\'), 'g')
    endfor
    exe cmd
  endfor
endfunction"}}}

" Utility functions                                                       {{{1
function! s:mkRegionWith(name, opts) abort                               "{{{
  let options = []
  for [k, v] in items(get(a:opts, 'options', {}))
    if v
      let options += [k]
    endif
  endfor
  for pat in get(a:opts, 'patterns', [])
    let excludenl = get(pat, 'excludenl', 0)
    let m         = get(pat, 'matchgroup', 'NONE')
    let m         = empty(m) ? 'NONE' : m
    let s = $'matchgroup={m}'
    for k in ['start', 'skip', 'end']
      let v = get(pat, k, v:null)
      if !empty(v)
        if excludenl && k == 'end'
          let s ..= ' excludenl'
        endif
        if type(v) == v:t_string
          let s ..= $' {k}=/{v}/'
        elseif type(v) == v:t_list
          let s ..= $' {k}=/{v[0]}/{join(v[1:], ',')}'
        else
          let s ..= $' {k}=//TODO'
        endif
      endif
    endfor
    let options += [s]
  endfor
  for opt in ['contains', 'nextgroup']
    let v = get(a:opts, opt, [])
    if !empty(v)
      let options += [$'{opt}={type(v) == v:t_string ? v : join(v, ',')}']
    endif
  endfor
  execute 'syn region' a:name join(options, ' ')
endfunction "}}}

" TODO: transparent?
function! s:mkNestedParens(type, start, end, contains) abort             "{{{
  let name     = 'rtorrentP' .. a:type
  let limit    = s:state.nested[a:type]
  let contains = a:contains + (limit > 1 ? [name] : [])
  for nest in rtorrent#nestrange(a:type)
    let lvl  = get(nest, a:type, 1)
    let next = extend(copy(nest), {a:type: lvl + 1})
    call s:mkRegionWith(rtorrent#nested(nest, name), #{
          \ options: #{contained: 1, keepend: 1, extend: 1, transparent: 0, fold: g:folding_parens && lvl == 1 },
          \ contains: rtorrent#nestedGroups(next, copy(contains)),
          \ patterns: [
          \    #{excludenl: 1, end: '$'},
          \    #{matchgroup: $'{name}Delimiter{lvl}', start: a:start, end: a:end},
          \    #{skip: '\\\_.'},
          \ ]})
  endfor
endfunction"}}}
function! s:mkNestedStrings(base, args = {}) abort                       "{{{
  for nest in rtorrent#nestrange('S')
    let lvl = get(nest, 'S')
    let delim = printf('\\\{%i}"', (1 << lvl - 1) - 1)
    " Alternative end patterns: EOF without line-continuation, outer string(s) end (no closing delimiter)
    let pats = [#{excludenl: 1, end: '$'}] " End EOL pattern
    let pats += range(1, lvl-1)->map({_,i -> #{end: [printf('\\\{%i}"', (1 << i-1)-1), 'me=s-1']}})
    let pats += [#{matchgroup: rtorrent#GetProp(lvl, a:args, 'matchgroup', ''), start: delim, end: delim}] " actual string's start & end
    let pats += [#{skip: printf('\\\{%i}\_.', (1 << lvl) - 1)}] " skip pattern
    call s:mkRegionWith(rtorrent#nested(nest, a:base), #{
          \ options: get(a:args, 'options', {}),
          \ contains: rtorrent#nestedGroups(extend(nest, #{S: lvl + 1}), rtorrent#GetProp(lvl, a:args, 'contains', [])),
          \ patterns: pats})
  endfor
endfunction"}}}
function! s:escN(n) abort                                                "{{{
  return a:n <= 0 ? '' : a:n == 1 ? '\\' : $'\\\{{{a:n}}}'
endfunction "}}}
function! s:mkCommands(cmds) abort                                       "{{{
  let groups = {}
  for nest in rtorrent#nestrange()
    let groups[rtorrent#nested(nest)] = {}
  endfor
  for cmd in a:cmds
    for [prefix, group] in s:mkCommandArgs(cmd)->items()
      let groups[prefix][group] = get(groups[prefix], group, []) + [cmd]
    endfor
  endfor
  for nest in rtorrent#nestrange()
    let prefix       = rtorrent#nested(nest)
    let prefixGroups = groups[prefix]
    let keysOrder    = [$'{prefix}Args1']
    for name in prefixGroups->keys()
      if name !=# keysOrder[0]
        let keysOrder += [name]
      endif
    endfor
    for nextgroup in keysOrder
      let common = 'contained skipwhite nextgroup=' .. nextgroup
      for cmd in prefixGroups[nextgroup]
        let group = get(cmd, 'group', '')
        if !get(cmd, 'regex', 0)
          exe 'syn keyword' $'{prefix}Command{group}Eq' common cmd.pattern
          exe 'syn keyword' $'{prefix}CommandDollarEq'  common cmd.pattern
        else
          exe 'syn match'   $'{prefix}Command{group}Eq' common $'+\<{cmd.pattern}\>+ display transparent contains=rtorrentMethodKnownName'
          exe 'syn match'   $'{prefix}CommandDollarEq'  common $'+\<{cmd.pattern}\>+ display'
        endif
      endfor
    endfor
  endfor
endfunction"}}}
function! s:mkCommandArgs(opts) abort                                    "{{{
  let args = []
  for x in get(a:opts, 'args', [])
    let opts = type(x) == v:t_string ? #{contains:[x]} : type(x) == v:t_list ? #{contains: x} : x
    let opts['contains'] = (get(opts, 'contains', []) + ['@rtorrentArgumentList'])->sort()->uniq()
    let args += [opts]
  endfor
  let res = {}
  for nest in rtorrent#nestrange()
    let res[rtorrent#nested(nest)] = s:mkArgs(nest, args)
  endfor
  return res
endfunction"}}}
function! s:mkArgs(nest, args) abort                                     "{{{
  let prefix = rtorrent#nested(a:nest)
  let name   = s:state.lookupArgCache(prefix, a:args)
  if !empty(name)
    return name
  endif
  let name      = s:state.putArgCache(prefix, a:args)
  let next      = a:args[1:]
  let opts      = get(a:args, 0, {})
  let strLevel  = get(a:nest, 'S', 1)
  let repeat    = get(opts, 'repeat', v:false)
  let contains  = get(opts, 'contains', [])
  let semicolon = strLevel > 1 || (get(a:nest, 'P', 1) <= 1 && get(a:nest, 'D', 1) <= 1 && get(a:nest, 'F', 1) <= 1)
  let nextgroup = (repeat ? [name] : !empty(next) ? [s:mkArgs(a:nest, next)] : []) + (semicolon ? ['rtorrentCommandEnd'] : [])
  " start: "="
  " start: ","  (curly brace commas don't count as arguments)
  " end: EOL
  " end: "," (nextgroup = next method argument (normally))
  " end: ";"  (this matching should trigger the "nextgroup=rtorrentCommandEnd" rule!)
  " skip: "\\\_."
  let patterns = [#{matchgroup: 'rtorrentEq', start: '='}]
  let patterns += get(a:nest, 'C', 1) <= 1 ? [#{matchgroup: 'rtorrentComma', start: ','}] : []
  let patterns += [#{end: '$'} ]
  let patterns += [#{matchgroup: 'rtorrentComma', end: [',', 'me=s-1'] }]
  let patterns += semicolon ? [#{matchgroup: 'rtorrentCommandEnd', end: [';', 'me=s-1']}] : []
  let patterns += [#{skip: s:escN((1 << strLevel) - 1) .. '\_.'}]

  call s:mkRegionWith(name, #{
          \ options: #{contained: 1, keepend: 0, extend: 0, transparent: 0},
          \ contains: rtorrent#nestedGroups(a:nest, contains),
          \ nextgroup: rtorrent#nestedGroups(a:nest, nextgroup),
          \ patterns: patterns,
          \})

  " In case ; is the first thing that matches, argument list is over and we
  " should avoid trying any nextgrop= matches anymore
  execute 'syn match' name '/;/' 'contained transparent extend contains=rtorrentCommandEnd'
  return name
endfunction"}}}

" EscapeChar (nested S)                                                   {{{1
" Escaped character inside string literal.
"
" Important to define before nested string patterns.

for level in range(1, s:state.nested.S)
  exe 'syn match' $'rtorrentS{level}EscapeChar +{s:escN((1<<level)-1)}\_.+ contained'
endfor

" TODO: enable: String (NoQuotes) (nested S)                              {{{1
"
" Strings that are not surrounded by quote delimiters.
"
" In e.g. list elements: "{ str1, str2, ... }"
"
" or method arguments: "print=(string.length, str)"

"let escapeGroups = ''
"let skipPatterns = ''
"for level in range(1, s:state.nested.S)
"  let esc = s:escN((1<<level)-1)
"  let escapeGroups ..= $'rtorrentS{level}EscapeChar,'
"  let skipPatterns = $'{esc}\_.' .. (empty(skipPatterns) ? '' : '\|') .. skipPatterns
"  exe 'syn region' rtorrent#nested(#{S: level}, 'rtorrentStringBare') 'contained keepend display'
"        \ $'contains={escapeGroups},rtorrentCtrlChar,rtorrentContinue'
"        \ 'start=+[^{{(,[:space:]"]+rs=s-1' $'skip=+{skipPatterns}+'
"        \ 'excludenl end=+$+'
"        \ 'end=+,+me=s-1'
"        \ 'end=+;+me=s-1'
"endfor

" String (Quoted) (nested S)                                              {{{1
"
" Strings (nested) that do not contain commands

call s:mkNestedStrings('rtorrentString', #{
      \ options: #{contained: 1, keepend: 1, extend: 0, fold: g:folding_strings },
      \ matchgroup: {_, lvl -> $'rtorrentStringDelimiter{lvl}'},
      \ contains:   {_, lvl -> ['@Spell', 'rtorrentContinueExtend', 'rtorrentString', 'rtorrentDollarCommand']
      \   + map(range(1, lvl), {_, x -> $'rtorrentS{x}EscapeChar' })
      \ }})

" String (command / eval)                                                 {{{1
"
" Strings (nested) that contain statements

" TODO extend?
call s:mkNestedStrings('rtorrentStringEval', #{
      \ options: #{contained: 1, keepend: 1, extend: 0, fold: g:folding_strings, transparent: 1},
      \ matchgroup: {_, lvl -> $'rtorrentStringDelimiter{lvl}'},
      \ contains:   {_, lvl -> ['@rtorrentCommandEqList', '@rtorrentObjectList', '@rtorrentArgumentList', '@rtorrentLiteral']
      \   + map(range(1, lvl), {_, x -> $'rtorrentS{x}EscapeChar' })
      \   + (lvl < s:state.nested.S ? ['rtorrentString'] : [])
      \}})

" "{ ... }" :: Curly braces (list) (nested S, C)                          {{{1

let s:parens_contain = ['@rtorrentObjectList', '@rtorrentCommandEqList']

" XXX: do curlies really need these extra groups (compared to the other
" parens)?
call s:mkNestedParens('C', '{', '}', s:parens_contain + ['rtorrentComma', 'rtorrentString', 'rtorrentStringBare'])

" "( ... )" :: Single parens (command eval) (nested S,P)                  {{{1

call s:mkNestedParens('P', '(', ')', s:parens_contain)

" "{( ... )}" :: Function lists (nested S, F)                             {{{1

" The lookahead in start= is to avoid matching (some instances of) "{(...), ...}"
" ie. parentheses '()' nested inside braces '{}'
call s:mkNestedParens('F', '\%#=1{(\ze\v%(\_[^()]*\)[^}])@500!', ')}', s:parens_contain)

" "(( ... ))" :: Double parentheses (deferred cmd)                        {{{1

call s:mkNestedParens('D', '\%#=1((\ze\v%(\_[^()]*\)[^)])@500!', '))', s:parens_contain)

" ArgumentList (cluster)                                                  {{{1
" syntax groups that all method arguments may always
" contain, reardless of type-specific configuration.

SynNested  syn cluster rtorrentArgumentList
      \ contains=@rtorrentLiteral
      \ contains=rtorrentContinueExpand
      \ contains=rtorrentPD,rtorrentPP,rtorrentPF,rtorrentPC
      \ contains=rtorrentEscapeChar
      \ contains=rtorrentDollarCommand

SynNestedS syn cluster rtorrentS{NEXTLEVEL}ArgumentList add=rtorrentS{SLEVEL}EscapeChar

" ObjectsList (cluster)                                                   {{{1
" items found in method arguments (...), list elements {...}, ...
SynNested  syn cluster rtorrentObjectList
      \ contains=@rtorrentLiteral
      \ contains=rtorrentContinueExpand
      \ contains=rtorrentPD,rtorrentPP,rtorrentPF,rtorrentPC

" Command*List (clusters)                                                 {{{1
SynNested  syn cluster rtorrentCommandEqList            contains=rtorrentCommandEq
SynNested  syn cluster rtorrentCommandDollarEqList      contains=rtorrentCommandDollarEq

" DollarCommand                                                           {{{1
" "$cmd=..." :: dollar begins a command eval interpolation. Next group starts
" method name & arguments.
SynNested  syn match   rtorrentDollarCommand display contained +\$\s*\<+ nextgroup=@rtorrentCommandDollarEqList skipwhite

" Known methods names and syntax                                          {{{1

call rtorrent#methods#load()

" Known commands & arguments
exe 'syn keyword rtorrentMethodKnownName contained' join(s:state.method_names(), ' ')

call s:mkCommands(s:state.commands())

" TODO clarify which names should be highlighted with which
syn match rtorrentMethodName  display contained +\<\h\k*+   contains=rtorrentMethodKnownName,rtorrentMethodScope
syn match rtorrentMethodScope display contained +\<\h\k*\.+ contains=rtorrentDot
syn match rtorrentDot         display contained +\.+

" Method groups                                                           {{{1
" Group all subgroups in one list
SynNested syn cluster rtorrentCommandEqList add=rtorrent{NEST}Command[ABC].*Eq

" Arguments: StringKey                                                    {{{1
" keyboard key as a string
syn match   rtorrentStringKey       display contained +[!\x23-\x27)*+\x2d-\x3a\x3c-\x5b\x5d-\x7a|}~]\++ contains=rtorrentCtrlChar,rtorrentOctalKey extend

" XXX: does not account for string nesting
syn region  rtorrentStringKey       display contained oneline matchgroup=rtorrentStringDelimiter1 start=+"+ skip=+\\.+ end=+"+ contains=rtorrentCtrlChar,rtorrentOctalKey,rtorrentS1EscapeChar

" Arguments: Type                                                         {{{1
" Types used in e.g. method.insert=: "simple", "string", "static", etc.
syn keyword rtorrentType            contained simple string const private value multi rlookup static nextgroup=rtorrentTypeDelimiter skipwhite
syn match   rtorrentTypeDelimiter   display contained "|" nextgroup=rtorrentType skipwhite

" Arguments: method_name                                                  {{{1
" When is an argument for e.g. method.set
syn match   rtorrentMethodNameArg   display contained +\<\h\k*\>+
syn match   rtorrentMethodNameArg   display contained +"\h\k*"+

" Operators & Delimiters                                                  {{{1
" These should be defined fairly late for sufficient priority
syn match   rtorrentEq              display contained "="
syn match   rtorrentComma           display contained ","
syn match   rtorrentDelimiter       display contained ","
syn match   rtorrentDelimiter       display contained ";"
syn match   rtorrentCommandEnd      display contained +;+

" Toplevel: Statement                                                     {{{1
" Transparent syntax item for one top-level statement E.g.  "foo = bar\..."
syn region  rtorrentStatement       fold transparent keepend start=+^\s*\h+rs=s skip=+\\$\n+ end=+\%#=1$+ contains=@rtorrentCommandTOP,@NoSpell
syn cluster rtorrentCommandTOP      contains=@rtorrentS1CommandEqList

" Toplevel: Comment                                                       {{{1
syn region  rtorrentComment         fold keepend start=+^\s*#+rs=s end=+^\s*[^#]+me=s-1 contains=@rtorrentCommentGroup
syn cluster rtorrentCommentGroup    contains=rtorrentTodo,@Spell
syn keyword rtorrentTodo            contained FIXME NOTE TODO XXX

" Line continuation                                                       {{{1

syn match   rtorrentContinue        contained        "\\$\n"
syn match   rtorrentContinueExtend  contained extend "\\$\n"

" Synchronizing (speed)                                                   {{{1

"syn sync fromstart

syn sync minlines=2 maxlines=25 linebreaks=0

syn sync linecont +\\$+

" sync point at the beginning of lines that begin a statement or are empty
" sync at top-level statements only, for correct nested highlights
syn sync match  rtorrentSyncTOP grouphere rtorrentStatement +\%(\\\n\)\@2<!\_^\ze\h+
syn sync region rtorrentSyncTOP start=+\_^\h+ skip=+\\\n+ end=+\\\@<!\_$+

" Highlight                                                               {{{1
hi def link rtorrentComment            Comment
hi def link rtorrentTodo               Todo

hi def link rtorrentBool               Boolean
hi def link rtorrentNumber             Number
hi def link rtorrentSize               Constant
hi def link rtorrentUnit               Type
hi def link rtorrentOctalKey           Special
hi def link rtorrentCtrlChar           SpecialChar
hi def link rtorrentTimeDays           Type
hi def link rtorrentTimeHours          Constant
hi def link rtorrentTimeMinutes        Constant
hi def link rtorrentTimeSeconds        Constant
hi def link rtorrentTimeDelimiter      Operator
hi def link rtorrentType               Type
hi def link rtorrentTypeDelimiter      Operator
hi def link rtorrentStringKey          Character
hi def link rtorrentEscapeChar         StringDelimiter

hi def link rtorrentDollarMethod       Special
hi def link rtorrentMethodNameArg      Identifier
hi def link rtorrentMethodKnownName    Keyword
hi def link rtorrentMethodScope        Type
hi def link rtorrentDot                Operator
hi def link rtorrentDelimiter          Delimiter
hi def link rtorrentComma              rtorrentDelimiter
hi def link rtorrentEq                 Operator
hi def link rtorrentCommandEnd         rtorrentDelimiter
hi def link rtorrentContinue           rtorrentDelimiter
hi def link rtorrentContinueExtend     rtorrentContinue

" Command groups                                                          {{{2
hi def link rtorrentCommandArgument    PreProc

" "cmd=..."
" "cmd,..."
SynNested hi def link rtorrentCommandEq       rtorrentMethodKnownName
" "$cmd=..."
SynNested hi def link rtorrentCommandDollarEq rtorrentDollarMethod
SynNested hi def link rtorrentDollarCommand   rtorrentDollarMethod

" Arguments                                                               {{{2
SynNested hi def link rtorrent{NEST}CommandArgumentEq rtorrentCommandArgument

" Nested strings                                                          {{{2
SynNestedS hi def link rtorrentS{SLEVEL}String     rtorrentString{SLEVEL}
SynNestedS hi def link rtorrentS{SLEVEL}StringBare rtorrentStringNoQuotes{SLEVEL}
SynNestedS hi def link rtorrentS{SLEVEL}EscapeChar rtorrentEscapeChar{SLEVEL}
call rtorrent#hldefine('rtorrentString',          rtorrent#syntax_strings_highlight,          s:state.nested.S)
call rtorrent#hldefine('rtorrentStringNoQuotes',  rtorrent#syntax_strings_highlight_unquoted, s:state.nested.S, {i -> #{linksto: $'rtorrentString{i}'}})
call rtorrent#hldefine('rtorrentStringDelimiter', rtorrent#syntax_strings_highlight_delim,    s:state.nested.S, {i -> #{linksto: $'rtorrentString{i}'}})
call rtorrent#hldefine('rtorrentEscapeChar',      rtorrent#syntax_strings_highlight_charesc,  s:state.nested.S, {i -> #{linksto: 'rtorrentEscapeChar'}})

" Braces/parentheses                                                      {{{2
call rtorrent#hldefine('rtorrentPCDelimiter',     rtorrent#syntax_nested_braces_hl,           s:state.nested.C)
call rtorrent#hldefine('rtorrentPPDelimiter',     rtorrent#syntax_nested_parens_hl,           s:state.nested.P)
call rtorrent#hldefine('rtorrentPDDelimiter',     rtorrent#syntax_nested_dparens_hl,          s:state.nested.D)
call rtorrent#hldefine('rtorrentPFDelimiter',     rtorrent#syntax_nested_flist_hl,            s:state.nested.F)

" Set b:current_syntax                                                    {{{1
let b:current_syntax = 'rtorrent'
" Restore variables                                                       {{{1
delcommand SynNested
delcommand SynNestedS
let &cpoptions = s:cpo_save
unlet s:cpo_save
