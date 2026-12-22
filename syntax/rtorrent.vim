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

let s:state = rtorrent#init_syn_state()

" Groups that have variants for different nested levels, e.g. rtorrentCommand -> rtorrentS1Command
let s:state['nested_groups'] =
      \ join(['ArgumentList', 'ObjectList', '\(Begin\|\)DollarCommand', 'Command[A-Z][A-Za-z]*'], '\|')

" Groups which only have variants for "S?" and no "S?C?", "S?P?" etc.
let s:state['nested_groups_string_only'] =
      \ join(['EscapeChar', 'String', 'StringEval', 'StringBare', 'P[PDFC]'], '\|')

" Keep track which syntax groups have been applied in this instance
let s:loaded_groups = {}

" For statistics
let b:rtorrent_syntax_cache_hits = 0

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
  let [_0, cmd, arg1, argsN; _] = matchlist(a:args, '^\(.\{-}\) \(rtorrent\S*\) \(.*\)')
  let optsl = []
  let optsm = {}
  for opt in argsN->split(' ')
    if opt =~# '^\(contains\|nextgroup\|add\|remove\)='
      let [_, k, v; _] = matchlist(opt, '^\(\S\{-}\)=\(.*\)')
      let optsm[k] = get(optsm, k, []) + v->split(',')
    else
      let optsl += [opt]
    endif
  endfor
  for nest in rtorrent#nestrange()
    exe cmd rtorrent#nested(nest, arg1)
          \ join(rtorrent#nested_template(nest, optsl), ' ')
          \ optsm->items()->map({_,x -> $'{x[0]}={join(rtorrent#nestedGroups(nest, x[1]),',')}'})->join(' ')
  endfor
endfunction"}}}

function! s:run_nested_string(args) abort                                "{{{
  " all instances of placeholders replaced in input command line:
  "
  "   {SLEVEL}     nesting level (number)
  "   {NEXTLEVEL}  next nesting level (number), e.g. SLEVEL+1
  "
  "   {NEST}       dept infix string for syntax group names; rtorrent{NEST}Me
  "
  "   `[v|...|]    replaced by the result of eval()'ing the string contained
  "   !$!...!$$!
  for nest in rtorrent#nestrange('S')
    let cmd = a:args
    let subs = #{
          \ SLEVEL: nest.S,
          \ NEST: $'S{nest.S}',
          \ NEXTLEVEL: nest.S + 1,
          \ }
    for [k, v] in subs->items()
      let cmd = substitute(cmd, $'{{{k}}}', escape(v, '\'), 'g')
    endfor
    while v:true
      let match = matchlist(cmd, '^\(\_.\{-}\)'..'`\[v|'..'\(\_.\{-}\)'..'|\]'.. '\(.*\)$')
      if empty(match)
        break
      endif
      let [_, a, r, b; _] = match
      let cmd = a .. eval(r) .. b
    endwhile
    exe cmd
  endfor
endfunction"}}}

" Utility functions                                                       {{{1
function! s:mkRegionWith(name, opts) abort                               "{{{
  let cmd = 'syn region ' .. a:name
        \ .. get(a:opts, 'options', {})->map({k,v -> v ? (' ' .. k) : ''})->values()->join()
  for opt in ['contains', 'nextgroup']
    let v = get(a:opts, opt, [])
    if !empty(v)
      let cmd ..= $' {opt}={type(v) == v:t_string ? v : join(v, ',')}'
    endif
  endfor
  "
  for pat in get(a:opts, 'patterns', [])
    let matchgrp  = get(pat, 'matchgroup')
    let excludenl = get(pat, 'excludenl', 0)
    let cmd ..= $' matchgroup={empty(matchgrp) ? 'NONE' : matchgrp}'
    for k in ['start', 'skip', 'end']
      let v = get(pat, k, v:null)
      if !empty(v)
        let cmd ..= excludenl && k == 'end' ? ' excludenl' : ''
        let cmd ..= type(v) == v:t_string ? $' {k}=/{v}/' : type(v) == v:t_list ? $' {k}=/{v[0]}/{join(v[1:], ',')}' : '!!unknown'
      endif
    endfor
  endfor
  execute cmd
  return cmd
endfunction "}}}

" TODO: transparent?
function! s:mkNestedParens(type, start, end, contains) abort             "{{{
  let limit = s:state.nested[a:type]
  let name = $'rtorrentP{a:type}'

  for nest in rtorrent#nestrange(a:type)
    let lvl = get(nest, a:type, 1)
    let inner = nest->copy()->extend({a:type: lvl + 1})
    let settings = #{
          \  contains:
          \    a:contains
          \    + (limit > 1 ? [name] : []),
          \  patterns: [
          \    #{ excludenl: 1, end: '$'}, #{
          \       matchgroup: $'{name}Delimiter{lvl}',
          \       start: a:start,
          \       end: a:end,
          \       skip: '\\\_.',
          \    },
          \  ],
          \  options: #{
          \    contained: 1,
          \    transparent: 0,
          \    keepend: 1,
          \    extend: 1,
          \    fold: $'{a:type}{lvl}' =~ rtorrent#config#get('syntax_nested_folding_enable'),
          \  },
          \}

    " See mkNestedStrings
    let settings.contains = rtorrent#nestedGroups(inner, settings.contains)

    call s:mkRegionWith(rtorrent#nested(nest, name), settings)
  endfor
endfunction"}}}

function! s:escN(n) abort                                                "{{{
  return a:n <= 0 ? '' : a:n == 1 ? '\\' : $'\\\{{{a:n}}}'
endfunction "}}}

function! s:mkCommands(cmds) abort                                       "{{{
  let items = []
  let grouped = {}
  for cmd in a:cmds
    let it = #{args:[], cmd:cmd}
    for x in get(cmd, 'args', [])
      let argopts = type(x) == v:t_string ? #{contains:[x]} : type(x) == v:t_list ? #{contains: x} : x
      let argopts['contains'] = sort(get(argopts, 'contains', []) + ['@rtorrentArgumentList'])->uniq()
      let it.args += [argopts]
    endfor
    let it['group'] = get(it.cmd, 'group', '')
    let items += [it]
    let grouped[it.group] = get(grouped, it.group, {})->extend({get(it.cmd,'id',get(it.cmd,'pattern')): it})
  endfor

  let s:state['cmd_groups'] = grouped

  for nest in rtorrent#nestrange()
    let prefix = rtorrent#nested(nest)
    for it in items
      let [nextgroup ; _] = s:mkArgs(prefix, nest, it.args)
      let common = 'contained skipwhite nextgroup=' .. nextgroup
      if !get(it.cmd, 'regex')
        exe 'syn keyword' $'{prefix}Command{it.group}Eq' common it.cmd.pattern
        exe 'syn keyword' $'{prefix}DollarCommand'       common it.cmd.pattern
      else
        exe 'syn match'   $'{prefix}Command{it.group}Eq' common $'+\<{it.cmd.pattern}\>+ display transparent contains=rtorrentMethodKnownName'
        exe 'syn match'   $'{prefix}DollarCommand'       common $'+\<{it.cmd.pattern}\>+ display'
      endif
    endfor
    " Default highlight links for grouped commands
    for grp in grouped->keys()
      exe 'hi def link' $'{prefix}Command{grp}Eq' $'rtorrentCommand{grp}'
    endfor
  endfor
  for grp in grouped->keys()
    exe 'hi def link' $'rtorrentCommand{grp}' 'rtorrentMethodKnownName'
  endfor
endfunction"}}}

function! s:restoreCachedSyntax(it) abort                                "{{{
  if exists('s:loaded_groups[a:it.name]')
    return
  endif
  for name in reverse(a:it.needed)
    if exists('s:loaded_groups[name]')
      continue
    endif
    let cached = s:state.lookupSynCache(name)
    if !empty(cached)
      exe cached.script
      let s:loaded_groups[name] = 1
      let b:rtorrent_syntax_cache_hits += 1
    else
      throw 'Error: expected to find in cache but did not: ' .. name
    endif
  endfor
  exe a:it.script
  let s:loaded_groups[a:it.name] = 1
  let b:rtorrent_syntax_cache_hits += 1
endfunction "}}}

function! s:mkArgs(prefix, nest, args) abort                             "{{{
  let prefix = rtorrent#nested(a:nest)
  let cached = s:state.lookupArgCache(prefix, a:args)
  let name   = get(cached, 'name')
  if get(cached, 'found')
    call s:restoreCachedSyntax(cached)
    return [name] + cached.needed
  endif
  let s:loaded_groups[name] = 1
  let strLevel  = get(a:nest, 'S', 1)
  let opts      = get(a:args, 0, {})
  let repeat    = get(opts, 'repeat', v:false)
  let next      = a:args[1:]
  let nextArgs = []
  if !repeat && !empty(next)
    let nextArgs = s:mkArgs(a:prefix, a:nest, next)
  endif
  let nextgroup = repeat ? [name] : !empty(next) ? [nextArgs[0]] : []
  let semicolon = strLevel > 1 || (get(a:nest, 'P', 1) <= 1 && get(a:nest, 'D', 1) <= 1 && get(a:nest, 'F', 1) <= 1)
  let nextgroup += semicolon ? ['rtorrentCommandEnd'] : []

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

  let created = s:mkRegionWith(name, #{
          \ options: #{contained: 1, keepend: 0, extend: 0, transparent: 0},
          \ contains: rtorrent#nestedGroups(a:nest, get(opts, 'contains', [])),
          \ nextgroup: rtorrent#nestedGroups(a:nest, nextgroup),
          \ patterns: patterns,
          \})

  " In case ; is the first thing that matches, argument list is over and we
  " should avoid trying any nextgrop= matches anymore
  let endPAT = 'syn match ' .. name .. ' /;/ contained transparent extend contains=rtorrentCommandEnd'
  exe endPAT
  let created ..= "\n" .. endPAT
  call s:state.putArgCache(name, created, nextArgs)
  return [name] + nextArgs
endfunction"}}}

" EscapeChar (nested S)                                                   {{{1
" Escaped character inside string literal.
"
" Important to define before nested string patterns.

SynNestedS syn match rtorrent{NEST}EscapeChar contained  +`[v|s:escN((1<<{SLEVEL})-1)|]\_.+

" Nested Strings                                                          {{{1

function! s:mkNestedStrings(name, modifier) abort                       "{{{
  for nest in rtorrent#nestrange('S')
    let lvl    = get(nest, 'S')

    " The nesting context within the contained string itself
    let nestIN = extend(nest->copy(), #{S: lvl + 1})
    let name   = rtorrent#nested(nest, a:name)
    let delim  = printf('\\\{%i}"', (1 << lvl - 1) - 1)

    let base = #{
          \  contains:
          "\     Contain the char escape sequences for this level and outer ones
          \      map(range(1, lvl), {_, x -> $'rtorrentS{x}EscapeChar'}),
          \
          \  options: #{
          \     contained: 1,
          \     keepend: 1,
          \     extend: 0,
          "\    Enable fold when user config has a pattern that matches:
          \     fold:  $'S{lvl}' =~ rtorrent#config#get('syntax_nested_folding_enable'),
          \  },
          \  patterns: [
          "\    End pattern: EOF without line-continuation
          \     #{excludenl: 1, end: '$'}
          \
          "\    Alternative end patterns outer string(s) end (no closing delimiter)
          \ ] + range(1, lvl - 1)->map({_, i -> #{end: [printf('\\\{%i}"', (1 << i-1)-1), 'me=s-1']}})
          \ + [#{
          "\    Actual string's start & end + skip pattern
          \     start: delim,
          \     end: delim,
          \     skip: printf('\\\{%i}\_.', (1 << lvl) - 1),
          \     matchgroup: $'rtorrentStringDelimiter{lvl}',
          \ }]}

    let settings = a:modifier(nest, lvl, base)

    " Adjust the contained syntax groups to be correct nested ones:
    let settings.contains = rtorrent#nestedGroups(nestIN, settings.contains)

    call s:mkRegionWith(name, settings)
  endfor
endfunction"}}}

" TODO: enable: String (NoQuotes) (nested S)                              {{{1
"
" Strings that are not surrounded by quote delimiters.
"
" In e.g. list elements: "{ str1, str2, ... }"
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

call s:mkNestedStrings('rtorrentString', { nest, level, config -> config->extend(#{
      \ contains: config.contains + [
      \    '@Spell',
      \    'rtorrentContinueExtend',
      \    'rtorrentString',
      \    'rtorrentBeginDollarCommand',
      \ ],
      \ })})

" String (command / eval)                                                 {{{1
"
" Strings (nested) that contain statements

" TODO extend?
call s:mkNestedStrings('rtorrentStringEval', { nest, level, config -> config->extend(#{
      \ options: config.options->extend(#{transparent: 1}),
      \
      \ contains: config.contains
      \  + (level < s:state.nested.S ? ['rtorrentString'] : [])
      \  + [
      \    '@rtorrentCommandEqList',
      \    '@rtorrentObjectList',
      \    '@rtorrentArgumentList',
      \    '@rtorrentLiteral',
      \ ],
      \ })})

" "{ ... }" :: Curly braces (list) (nested S, C)                          {{{1

let s:parens_contain = ['@rtorrentObjectList', '@rtorrentCommandEqList']

" XXX: do curlies really need these extra groups (compared to the other
" parens)?
call s:mkNestedParens('C', '{', '}', s:parens_contain + [
      \ 'rtorrentComma',
      \ 'rtorrentString',
      \ 'rtorrentStringBare',
      \])

" "( ... )" :: Single parens (command eval) (nested S,P)                  {{{1

call s:mkNestedParens('P', '(', ')', s:parens_contain)

" "{( ... )}" :: Function lists (nested S, F)                             {{{1

" The lookahead is to prevent the region beginning in a "{(...), ...}".

call s:mkNestedParens('F', '\%#=1{(\ze\v%(\_[^()]*\)[^}])@500!', ')}', s:parens_contain)

" "(( ... ))" :: Double parentheses (deferred cmd)                        {{{1

call s:mkNestedParens('D', '\%#=1((\ze\v%(\_[^()]*\)[^)])@500!', '))', s:parens_contain)

" ArgumentList (cluster)                                                  {{{1
"
" syntax groups that all method arguments may always contain, reardless of
" type-specific configuration.

SynNested  syn cluster rtorrentArgumentList
      \ contains=@rtorrentLiteral
      \ contains=rtorrentContinueExpand
      \ contains=rtorrentPD,rtorrentPP,rtorrentPF,rtorrentPC
      \ contains=rtorrentEscapeChar
      \ contains=rtorrentBeginDollarCommand

SynNestedS syn cluster rtorrentS{NEXTLEVEL}ArgumentList add=rtorrentS{SLEVEL}EscapeChar

" ObjectsList (cluster)                                                   {{{1
" items found in method arguments (...), list elements {...}, ...
SynNested  syn cluster rtorrentObjectList
      \ contains=@rtorrentLiteral
      \ contains=rtorrentContinueExpand
      \ contains=rtorrentPD,rtorrentPP,rtorrentPF,rtorrentPC

" Command*List (clusters)                                                 {{{1
" Populated below, when the method have been defined
SynNested  syn cluster rtorrentCommandEqList          contains=NONE
SynNested  syn cluster rtorrentDollarCommandList      contains=NONE

" DollarCommand                                                           {{{1
" "$cmd=..." :: dollar begins a command eval interpolation. Next group starts
" method name & arguments.
SynNested  syn match   rtorrentBeginDollarCommand display contained +\$\s*\<+ nextgroup=@rtorrentDollarCommandList skipwhite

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
SynNested syn cluster  rtorrentCommandEqList add=rtorrent{NEST}Command.*Eq

SynNested syn cluster  rtorrentDollarCommandList add=rtorrent{NEST}DollarCommand.*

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

syn sync minlines=1 maxlines=50 linebreaks=0

syn sync linecont +\\$+

" sync point at the beginning of lines that begin a statement or are empty
" sync at top-level statements only, for correct nested highlights

syn sync match  rtorrentSyncTOP grouphere rtorrentStatement +^\s*\ze\h+
syn sync match  rtorrentSyncTOP grouphere rtorrentComment   +^\s*\ze#+

syn sync region rtorrentSyncTOP start=+^\s*\h+ start=+^\s*[^#]$+ skip=+\\$\n+ end=+$+

syn sync match  rtorrentSyncLineClear +^$+    nextgroup=rtorrentSyncTOP,rtorrentSyncLineClear
syn sync match  rtorrentSyncLineClear +\\$\n+ nextgroup=rtorrentSyncTOP,rtorrentSyncLineClear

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

hi def link rtorrentDollar             Special
hi def link rtorrentMethodNameArg      Identifier
hi def link rtorrentMethodKnownName    Keyword
hi def link rtorrentMethodScope        Type
hi def link rtorrentDot                Operator
hi def link rtorrentEq                 Operator
hi def link rtorrentComma              rtorrentCommandEnd
hi def link rtorrentCommandEnd         Delimiter
hi def link rtorrentContinue           rtorrentEscapeChar
hi def link rtorrentContinueExtend     rtorrentContinue

" Command groups                                                          {{{2
hi def link rtorrentCommandArgument    PreProc

" "cmd=..."
" "cmd,..."
SynNested hi def link rtorrentCommandEq          rtorrentMethodKnownName
" "$cmd=..."
SynNested hi def link rtorrentBeginDollarCommand rtorrentDollar
SynNested hi def link rtorrentDollarCommand      rtorrent{NEST}BeginDollarCommand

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
