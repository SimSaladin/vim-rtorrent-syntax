" ==============================================================================
" Vim syntax file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" ==============================================================================
" INTRO                                                                   {{{1
scriptencoding utf-8
if exists('b:current_syntax')
  finish
endif
let s:cpo_save = &cpoptions
set cpoptions&vim
"}}}1
" :syn foldlevel                                                          {{{1
syn foldlevel minimum

" :syn iskeyword                                                          {{{1
" Include "." in keywords
syn iskeyword @,48-57,192-255,_,.

" Simple values                                                           {{{1
syn cluster rtorrentLiteral contains=rtorrentBool,rtorrentNumber,rtorrentSize,rtorrentCtrlChar

" Boolean                                                                 {{{2
syn keyword rtorrentBool     contained true false yes no on off enable disable

" Number                                                                  {{{2
syn match   rtorrentNumber   display contained "-\?\<\d\+\%(\.\d\+\)\?"
syn match   rtorrentSize     display contained "\c\<\d\+[KMG]\>" contains=rtorrentUnit
syn match   rtorrentUnit     display contained "\a\+"

" CtrlChar: Control character (e.g. Ctrl+KEY): "^Q", "^A".
syn match   rtorrentCtrlChar display contained +\^[\x21-\x2b\x2d-\x3a\x3c-\x5b\x5d-\x7e]+

" OctalKey: 4-digit octal used to refer to special keys E.g. "5424"
syn match   rtorrentOctalKey display contained +\<\o\{4}\>+

" Time & intervals                                                        {{{2
" Time specification e.g. "hh:mm[:ss]".
" time interval e.g. "[dd:]hh:mm[:ss]".
" ...as recognized by (at least) "schedule="
syn match rtorrentTime          display contained transparent +\<\d\+:\d\+\>+      contains=rtorrentTimeHours
syn match rtorrentTime          display contained transparent +\<\d\+:\d\+:\d\+\>+ contains=rtorrentTimeHours

syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+\>+             contains=rtorrentTimeHours
syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+:\d\+\>+        contains=rtorrentTimeHours
syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+:\d\+\>:\d\+\>+ contains=rtorrentTimeDays

syn match rtorrentTimeSeconds   display contained +\d\++
syn match rtorrentTimeMinutes   display contained +\d\++
syn match rtorrentTimeMinutes   display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeSeconds
syn match rtorrentTimeHours     display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeMinutes
syn match rtorrentTimeDays      display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeHours

syn match rtorrentTimeDelimiter display contained +:+

" State init                                                              {{{1
let s:state = rtorrent#init_syn_state()

" String functions                                                        {{{1
function! s:mkNestedStrings(base, args = {}) abort                       "{{{
  " @param args.matchgroup string | (level:number -> string)
  " @param args.contains   list[string] | (level:number -> list[string])
  " @param args.options
  let limit = s:state.nested.S
  let opts  = get(a:args, 'options', [])
  for nest in rtorrent#nestrange([], v:true)
    let lvl        = get(nest, 'S')
    let group      = rtorrent#nested(nest, a:base)
    let matchgroup = rtorrent#GetProp(lvl, a:args, 'matchgroup', '')
    let contains   = rtorrent#GetProp(lvl, a:args, 'contains', [])
    let delim = s:GetStringDelimPat('"', lvl)

    " Alternative end patterns: EOF without line-continuation,
    " outer string(s) end (no closing delimiter)
    let patterns = []
    let patterns += range(1, lvl - 1)->map({_, i -> $'end=+{s:GetStringDelimPat('"', i)}+me=s-1' })
    let patterns += [$'matchgroup={matchgroup} start=+{delim}+ excludenl end=+{delim}+']
    let patterns += ['skip=+\\\n+']
    let patterns += ['matchgroup=NONE excludenl end=+$+']

    call extend(nest, #{S: lvl + 1})
    execute 'syn region' group join(opts, ' ') join(patterns, ' ') 'contains=' .. join(rtorrent#nestedGroups(nest, contains), ',')

    exe 'hi def link' group a:base .. lvl
    if matchgroup !=# a:base .. lvl
      execute 'hi def link' matchgroup a:base .. lvl
    endif
  endfor
endfunction"}}}
function! s:nestedEscStrings(name, limit) abort                          "{{{
  let res = []
  let esc = 0
  for lvl in range(1, a:limit)
    let esc = (esc * 2) + 1
    let name = rtorrent#nested(#{S: lvl}, a:name)
    let res += [#{level: lvl, esc: esc, name: name}]
  endfor
  return res
endfunction "}}}
function! s:GetStringDelimPat(char, depth) abort                         "{{{
  let esc = 0
  for i in range(1, a:depth - 1)
    let esc = (esc * 2) + 1
  endfor
  let pat = $'\%#=1\%(\%(\_^\|[^\\]\)\%({s:escN((esc+1)*2)}\)*\)\@{(esc+2)*3}<='
        \ .. s:escN(esc) .. a:char
  return pat
endfunction"}}}
function! s:escL(l, x = 0) abort                                         "{{{
  let esc = 0
  for i in range(1, a:l)
    let esc = (esc * 2) + 1
  endfor
  return s:escN(esc + a:x)
endfunction "}}}
function! s:escN(n) abort                                                "{{{
  return a:n <= 0 ? '' : a:n == 1 ? '\\' : $'\\\{{{a:n}}}'
endfunction "}}}

" highlight in vim: syn keyword vimSyntax SynNested skipwhite nextgroup=vimSyntax
com! -nargs=* SynNested call s:run_nested(<q-args>)

function! s:run_nested(args) abort                                       "{{{
  let [_0, syncmd, group, tail; _] = matchlist(a:args, '^\(.\{-}\) \(rtorrent\S*\) \(.*\)')
  let opts = []
  let mopts = {}
  for opt in tail->split(' ')
    if opt =~# '^contains=\|nextgroup='
      let [_, k, v; _] = matchlist(opt, '^\(\S\{-}\)=\(.*\)')
      let mopts[k] = v->split(',')
    else
      let opts += [opt]
    endif
  endfor
  for nest in rtorrent#nestrange()
    exe syncmd rtorrent#nested(nest, group) join(opts, ' ')
          \ mopts->items()->map({_0, x -> $'{x[0]}={join(rtorrent#nestedGroups(nest, x[1]), ',')}'})->join(' ')
  endfor
endfunction"}}}

" @rtorrentObjectsList                                                    {{{1

SynNested syn cluster rtorrentObjectList contains=rtorrentContinue,rtorrentDelimiter,rtorrentPP,rtorrentPD,rtorrentPF,rtorrentPC

" @rtorrentArgumentList                                                   {{{1
"
" List of syntax groups that command arguments always contain.
" In particular in addition to method-specific config.
SynNested syn cluster rtorrentArgumentList contains=rtorrentContinueExtend,rtorrentEscapeChar,rtorrentDelimiter,rtorrentPP,rtorrentPD,rtorrentPF,rtorrentPC,rtorrentDollarCommand

for s0 in range(1, s:state.nested.S)
  for s1 in range(s0 + 1, s:state.nested.S)
    exe $'syn cluster rtorrentS{s1}ArgumentList add=rtorrentS{s0}EscapeChar'
  endfor
endfor

" EscapeChar: escaped character inside string literal                     {{{1
" Important to define before nested string patterns.
for x in s:nestedEscStrings('rtorrentEscapeChar', s:state.nested.S)
  exe 'syn match'   x.name $'"{s:escN(x.esc)}."' 'contained display'
  exe 'hi def link' x.name $'rtorrentEscapeChar{x.level}'
  exe 'hi def link'        $'rtorrentEscapeChar{x.level}' 'rtorrentEscapeChar'
endfor

" StringBare: Strings that are not surrounded by quote delimiters.        {{{1
for x in s:nestedEscStrings('rtorrentStringBare', s:state.nested.S)
  let pat = $'\%({s:escN(x.esc)}.\|[^\\,[:space:][:cntrl:]{{("]\)'
        \.. $'\%({s:escN(x.esc)}.\|[^\\,[:space:][:cntrl:]]\)*'
  exe 'syn match' x.name $'+{pat}+' 'contained' $'contains=rtorrentS{x.level}EscapeChar,rtorrentCtrlChar'
  exe 'hi def link' x.name $'rtorrentString{x.level}'
endfor

" String: Strings (nested) that do not contain commands                   {{{1
call s:mkNestedStrings('rtorrentString', #{
      \ options: ['contained keepend extend fold'],
      \ matchgroup: {_, lvl -> $'rtorrentStringDelimiter{lvl}'},
      \ contains: {_, lvl -> [
      \   '@Spell',
      \   'rtorrentContinue',
      \   $'rtorrentS{lvl}EscapeChar',
      \   'rtorrentString',
      \   'rtorrentDollarCommand',
      \ ]},
      \})

" StringEval: Strings (nested) that contain statements                    {{{1
call s:mkNestedStrings('rtorrentStringEval', #{
      \ options: ['contained keepend extend fold transparent'],
      \ matchgroup: {_, lvl -> $'rtorrentStringDelimiter{lvl}'},
      \ contains: { _, lvl -> [
      \   '@rtorrentArgumentList',
      \   '@rtorrentObjectList',
      \   '@rtorrentLiteral',
      \   'rtorrentCommandEq',
      \ ] + (lvl < s:state.nested.S ? ['rtorrentString'] : []) },
      \})

" Braces & Parentheses                                                    {{{1
function! s:mkNestedParens(type, start, end, contains) abort             "{{{
  let name     = $'rtorrentP{a:type}'
  let limit    = s:state.nested[a:type]
  let contains = a:contains + (limit > 1 ? [name] : [])
  for nest in rtorrent#nestrange(a:type, v:true)
    let lvl = get(nest, a:type, 1)
    execute 'syn region' rtorrent#nested(nest, name) 'contained keepend extend fold transparent'
          \ $'contains={join(rtorrent#nestedGroups(nest->extend({a:type: lvl + 1}), contains), ',')}'
          \ $'matchgroup={name}Delimiter{lvl} start="{a:start}" end="{a:end}"'
          \ 'skip=+\\\n+'
          \ 'excludenl end=+$+'
  endfor
endfunction"}}}

" Curly braces/list "{ ... }".
call s:mkNestedParens('C', '{', '}', ['@rtorrentObjectList', 'rtorrentCommandEq', 'rtorrentString', 'rtorrentStringBare'])

" Single parentheses/command eval "( <cmd>[, <arg>...] )".
call s:mkNestedParens('P', '(', ')', ['@rtorrentObjectList', 'rtorrentCommandComma'])

" Function list "{( ... )}".
" The lookahead in start= is to avoid matching (some instances of) "{(...), ...}"
" ie. parentheses '()' nested inside braces '{}'
call s:mkNestedParens('F', '{(' .. '\%(\%(\\\_.\|[^()]\)\{-})[^}]\)\@40!', ')}', ['@rtorrentObjectList', 'rtorrentCommandComma'])

" Double parens/deferred command "((<command>[, <args>...]))".
call s:mkNestedParens('D', '((' .. '\%(\%(\\\_.\|[^()]\)\{-})[^)]\)\@40!', '))', ['@rtorrentObjectList', 'rtorrentCommandComma'])

" Commands                                                                {{{1
" Utility functions                                                       {{{2
function! s:mkCommands(cmds) abort                                       "{{{
  let groups = {}
  for nest in rtorrent#nestrange()
    let prefix = rtorrent#nested(nest)
    let groups[prefix] = {}
  endfor
  for cmd in a:cmds
    let x = s:mkCommandArgs(cmd)
    for [prefix, group] in x->items()
      let groups[prefix][group] = get(groups[prefix], group, []) + [cmd]
    endfor
  endfor
  for nest in rtorrent#nestrange()
    let prefix = rtorrent#nested(nest)
    let ngroups = groups[prefix]
    let iter = [prefix .. 'Args1']
    for [n,x] in items(ngroups)
      if n !=# prefix .. 'Args1'
        let iter += [n]
      endif
    endfor
    for nextgroup in iter
      let xs = ngroups[nextgroup]
      let common = 'contained skipwhite nextgroup=' .. nextgroup
      for x in xs
        if !get(x, 'regex', 0)
          exe 'syn keyword' $'{prefix}CommandEq'            x.pattern common
          exe 'syn keyword' $'{prefix}CommandComma'         x.pattern common
          exe 'syn keyword' $'{prefix}CommandDollarEq'      x.pattern common
        else
          exe 'syn match' $'{prefix}CommandEq'       $'/\<{x.pattern}\ze[=\\[:space:]]/  transparent contains=rtorrentMethodKnownName'  common
          exe 'syn match' $'{prefix}CommandComma'    $'/\<{x.pattern}\ze[,)\\[:space:]]/ transparent contains=rtorrentMethodKnownName' common
          exe 'syn match' $'{prefix}CommandDollarEq' $'/\<{x.pattern}\ze[=\\[:space:]]/' common
        endif
      endfor
    endfor
  endfor
endfunction"}}}

function! s:mkCommandArgs(opts) abort                                    "{{{
  let argss = []
  for x in get(a:opts, 'args', [])
    let opts = type(x) == v:t_string ? #{contains:[x]} : type(x) == v:t_list ? #{contains: x} : x
    let opts['contains'] = (get(opts, 'contains', []) + ['@rtorrentArgumentList'])->sort()->uniq()
    let argss += [opts]
  endfor
  let res = {}
  for nest in rtorrent#nestrange()
    let prefix    = rtorrent#nested(nest)
    let nextgroup = s:mkArgs(nest, argss)
    let res[prefix] = nextgroup
  endfor
  return res
endfunction"}}}

function! s:mkArgs(nest, args) abort                                     "{{{
  " @param opts.repeat    bool
  " @param opts.contains  list[string]
  " @param opts.nextgroup list[string] []
  let prefix = rtorrent#nested(a:nest)
  let name = s:state.lookupArgCache(prefix, a:args)
  if !empty(name)
    return name
  endif
  let name = s:state.putArgCache(prefix, a:args)

  let opts      = get(a:args, 0, {})
  let next      = a:args[1:]
  let repeat    = get(opts, 'repeat', v:false)
  let contains  = get(opts, 'contains', [])
  let nextgroup = (repeat ? [name] : !empty(next) ? [s:mkArgs(a:nest, next)] : [])
        \ + ['rtorrentCommandEnd']

  let sl = get(a:nest, 'S', 1)

  let patterns = ['matchgroup=rtorrentEq start=+=+']
  " curly brace commas don't count as arguments
  let patterns += get(a:nest, 'C', 1) <= 1 ? ['matchgroup=rtorrentDelimiter start=+,+'] : []
  let patterns += [$'skip=+{s:escL(sl - 1, 1)}\%({s:escN(sl - 1)}.\|.\)+']
  let patterns += ['matchgroup=NONE end=+$+ end=+,+me=s-1']
  if get(a:nest, 'S', 1) > 1 || (get(a:nest, 'P', 1) <= 1 && get(a:nest, 'D', 1) <= 1 && get(a:nest, 'F', 1) <= 1)
    let patterns += ['matchgroup=NONE end=+;+me=s-1']
  endif
  execute 'syn region' name 'contained transparent keepend skipwhite'
        \ join(patterns, ' ')
        \ !empty(contains) ? $'contains={join(rtorrent#nestedGroups(a:nest, contains), ',')}' : ''
        \ !empty(nextgroup) ? $'nextgroup={join(rtorrent#nestedGroups(a:nest, nextgroup), ',')}' : ''
  execute 'syn match' name '/;/' 'contained contains=rtorrentCommandEnd'
  return name
endfunction"}}}

" Create syntax rules                                                     {{{2
call rtorrent#methods#load()

syn match rtorrentMethodName  display contained +\h\k*+   contains=rtorrentMethodScope
syn match rtorrentMethodScope display contained +\h\k*\.+ contains=rtorrentDot
syn match rtorrentDot         display contained +\.+

" known method names
exe 'syn keyword rtorrentMethodKnownName contained containedin=rtorrentMethodName' join(s:state.method_names(), ' ')

" Commands & arguments
call s:mkCommands(s:state.commands())

SynNested syn match rtorrentDollarCommand /\$\s*\</ contained skipwhite nextgroup=rtorrentCommandDollarEq

" "cmd=..."
" "cmd,..."
" "$cmd=..."
SynNested hi def link rtorrentCommandEq       rtorrentMethodKnownName
SynNested hi def link rtorrentCommandComma    rtorrentMethodKnownName
SynNested hi def link rtorrentCommandDollarEq rtorrentDollarMethod
SynNested hi def link rtorrentDollarCommand   rtorrentDollarMethod

" Methods: argument.*                                                     {{{2
syn keyword rtorrentArgument contained containedin=rtorrentMethodName
      \ argument.0 argument.1 argument.2 argument.3

" Arguments: StringKey                                                    {{{2
" keyboard key as a string
syn match   rtorrentStringKey       contained +[!\x23-\x27)*+\x2d-\x3a\x3c-\x5b\x5d-\x7a|}~]\++ contains=rtorrentCtrlChar,rtorrentOctalKey extend

" XXX: does not account for string nesting
syn region  rtorrentStringKey       display contained oneline matchgroup=rtorrentStringDelimiter1 start=+"+ skip=+\\.+ end=+"+ contains=rtorrentCtrlChar,rtorrentOctalKey,rtorrentS1EscapeChar

" Arguments: Type                                                         {{{2
" Types used in e.g. method.insert=: "simple", "string", "static", etc.
syn keyword rtorrentType            contained simple string const private value multi rlookup static nextgroup=rtorrentTypeDelimiter skipwhite
syn match   rtorrentTypeDelimiter   display contained "|" skipwhite nextgroup=rtorrentType

" Arguments: method_name                                                  {{{2
" When is an argument for e.g. method.set
syn match   rtorrentMethodNameArg   display contained +\h\k*+
syn match   rtorrentMethodNameArg   display contained +"\h\k*"+

" Operators & Delimiters                                                  {{{1
" These should be defined fairly late for sufficient priority
syn match   rtorrentEq              display contained "="
syn match   rtorrentDelimiter       display contained ","
syn match   rtorrentDelimiter       display contained ";"
syn match   rtorrentCommandEnd      display contained +;+

hi def link rtorrentCommandEnd rtorrentDelimiter

syn match   rtorrentContinue        contained "\\\n"
syn match   rtorrentContinueExtend  contained extend "\\\n"

hi def link rtorrentContinueExtend rtorrentContinue

" Statement                                                               {{{1
" Transparent syntax item for one top-level statement E.g.  "foo = bar\..."
syn region  rtorrentStatement       fold keepend transparent start=+^\h+rs=s-1 skip=+\\\n+ excludenl end=+$+ contains=@rtorrentCommandTOP,@NoSpell

syn cluster rtorrentCommandTOP      contains=rtorrentS1CommandEq

" Comments                                                                {{{1
syn cluster rtorrentCommentGroup    contains=rtorrentTodo,@Spell
syn region  rtorrentComment         fold keepend start=+^\s*#+ skip=+\n\s*#+ excludenl end=+$+ contains=@rtorrentCommentGroup
syn keyword rtorrentTodo            contained FIXME NOTE TODO XXX

" Highlight settings                                                      {{{1

hi def link rtorrentComment          Comment
hi def link rtorrentTodo             Todo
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
hi def link rtorrentDollarMethod       Special
hi def link rtorrentDollar             Special
hi def link rtorrentMethodKnownName    Keyword
hi def link rtorrentCmds_builtin       Keyword
hi def link rtorrentArgument           PreProc
hi def link rtorrentMethodNameArg      Identifier
hi def link rtorrentType               Type
hi def link rtorrentTypeDelimiter      Operator
hi def link rtorrentTimeDelimiter      Operator
hi def link rtorrentMethodScope        Type
hi def link rtorrentDot                Operator
hi def link rtorrentContinue         rtorrentDelimiter
hi def link rtorrentDelimiter        Delimiter
hi def link rtorrentEq               Operator
hi def link rtorrentEscapeChar StringDelimiter
hi def link rtorrentStringKey  Character
hi def link rtorrentStringBare rtorrentString1

function! s:doNestedHL(prefix, defs, limit) abort                        "{{{
  " Rotate nested delimiter colors
  if len(a:defs) <= 1
    return
  endif
  for i in range(1, a:limit)
    let def = i > a:limit ? (a:prefix .. i % len(a:defs) + 1) : a:defs[i - 1]
    exe 'hi def' (def =~# '=' ? '' : 'link') a:prefix .. i def
  endfor
endfunction "}}}

call s:doNestedHL('rtorrentString',      rtorrent#syntax_nested_strings_hl, s:state.nested.S)
call s:doNestedHL('rtorrentPCDelimiter', rtorrent#syntax_nested_braces_hl,  s:state.nested.C)
call s:doNestedHL('rtorrentPPDelimiter', rtorrent#syntax_nested_parens_hl,  s:state.nested.P)
call s:doNestedHL('rtorrentPDDelimiter', rtorrent#syntax_nested_dparens_hl, s:state.nested.D)
call s:doNestedHL('rtorrentPFDelimiter', rtorrent#syntax_nested_flist_hl,   s:state.nested.F)

" Synchronizing (speed)                                                   {{{1

syntax sync maxlines=100
syntax sync linecont +\\$+
syntax sync linebreaks=2

" sync point at the beginning of lines that begin a statement or are empty
" sync at top-level statements only, for correct nested highlights
syntax sync match  rtorrentSyncTOP grouphere rtorrentStatement +^\%(\\\n\)\@2<!\ze\h+
syntax sync region rtorrentSyncTOP start=+^\h+ skip=+\\\n+ excludenl end=+$+

" sync point at the beginning of comment lines
syntax sync match  rtorrentSyncTOP grouphere rtorrentComment +^\%(\\\n\)\@2<!\ze\s*#+
syntax sync region rtorrentSyncTOP start=+^\s*#+ skip=+\n\s*#+ excludenl end=+$+

" Set b:current_syntax                                                    {{{1
let b:current_syntax = 'rtorrent'
" Restore variables                                                       {{{1
delcommand SynNested
let &cpoptions = s:cpo_save
unlet s:cpo_save
