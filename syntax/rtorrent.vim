" ==============================================================================
" Vim syntax file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" ==============================================================================
scriptencoding utf-8
" Highlight:
"   <url:vimscript:syn keyword vimSyntax SynNested SynNestedS skipwhite nextgroup=vimSyntax,vimHighlight>
"
"  "{ ... }"  :: Curly braces (list)             :: nested S,C
"  "( ... )"  :: Single parens (eval)            :: nested S,P
" "(( ... ))" :: Double parentheses (defer eval) :: nested S,D
" "{( ... )}" :: Function lists                  :: nested S,F
"
" Check for existing syntax                                               {{{1
if exists('b:current_syntax')
  finish
endif

" Reset and save compatible                                               {{{1
let s:cpo_save = &cpoptions
set cpoptions&vim
"}}}1
" State & Configuration                                                   {{{1

let s:state = rtorrent#init_syn_state()

" Groups that have variants for different nested levels, e.g. rtorrentCommand -> rtorrentS1Command
let s:state['nested_groups'] =
      \ join(['ArgumentList', 'ObjectList', 'DollarCommand', 'Command[A-Z][A-Za-z]*',
      \ 'CurlyItem',
      \ ], '\|')

" Groups which only have variants for "S?" and no "S?C?", "S?P?" etc.
let s:state['nested_groups_string_only'] =
      \ join(['EscapeChar', 'String', 'StringEval', 'StringBare', 'P[PDFC]', 'BeginDollarCommand',
      \ ], '\|')

" Keep track which syntax groups have been applied in this instance
let s:loaded_groups = {}

" For statistics
let b:rtorrent_syntax_cache_hits = 0

" Configure the syntax foldmethod                                         {{{2
syn foldlevel minimum

" Define keyword characters for syntax                                    {{{2

" Include "." in keywords
syn iskeyword @,48-57,192-255,_,.

" Comments (TOP)                                                          {{{1
syn region  rtorrentComment         fold keepend start=+^\s*#+rs=s end=+^\s*[^#]+me=s-1 contains=@rtorrentCommentGroup
syn keyword rtorrentTodo            contained FIXME NOTE TODO XXX
" Extensible cluster for items contained inside comments
syn cluster rtorrentCommentGroup    contains=rtorrentTodo,@Spell

" Statement (TOP)                                                         {{{1
" FIXME should probably just be the first contained .*CommandEq region
" Transparent syntax item for one top-level statement E.g.  "foo = bar\..."
syn region  rtorrentStatement       fold transparent keepend start=+^\s*\h+rs=s skip=+\\$\n+ end=+\%#=1$+ contains=@rtorrentCommandTOP,@NoSpell
syn cluster rtorrentCommandTOP      contains=@rtorrentS1CommandEqList

" Literals (simple values)                                                {{{1
syn cluster rtorrentLiteral contains=rtorrentBool,rtorrentNumber,rtorrentSize,rtorrentCtrlChar

" Booleans:                                                               {{{2
syn keyword rtorrentBool     contained true false yes no on off enable disable

" Number AND Size: E.g. "123", "-123", "1.23G", "1200K", ...              {{{2
syn match   rtorrentNumber   display contained "-\?\<\d\+\%(\.\d\+\)\?"
syn match   rtorrentSize     display contained "\c\<\d\+[KMG]\>" contains=rtorrentUnit
syn match   rtorrentUnit     display contained "\a\+"

" CtrlChar: Control character (e.g. Ctrl+KEY): "^Q", "^A".                {{{2
syn match   rtorrentCtrlChar display contained +\^[\x21-\x2b\x2d-\x3a\x3c-\x5b\x5d-\x7e]+

" OctalKey: 4-digit octal used to refer to special keys E.g. "5424".      {{{2
syn match   rtorrentOctalKey display contained +\<\o\{4}\>+

" Internal utilities                                                      {{{1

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

function! s:mkNestedParens(type, start, end, contains) abort             "{{{
  let limit = s:state.nested[a:type]
  let name = $'rtorrentP{a:type}'

  for nest in rtorrent#nestrange(a:type)
    let lvl = get(nest, a:type, 1)
    let inner = nest->copy()->extend({a:type: lvl + 1})
    let settings = #{
          \  contains: a:contains,
          \  patterns: [
          \    #{start: a:start, skip: '\\\_.', end: a:end, matchgroup: $'{name}Delimiter{lvl}'},
          \    #{excludenl: 1, end: '\%#=1$'},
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

function! s:mkNestedStrings(name, delim, modifier) abort                 "{{{
  for nest in rtorrent#nestrange('S')
    let lvl = get(nest, 'S')
    " The nesting context within the contained string itself
    let nestIN = extend(nest->copy(), #{S: lvl + 1})
    let name   = rtorrent#nested(nest, a:name)
    let delim  = s:escN((1 << lvl - 1) - 1) .. a:delim

    let base = #{
          \  contains:
          "\     Contain the char escape sequences for this level and outer ones
          \      map(range(1, lvl), {_, x -> $'rtorrentS{x}EscapeChar'}),
          \
          \  options: #{
          \     contained: 1,
          \     keepend: 1,
          \     extend: 1,
          "\    Enable fold when user config has a pattern that matches:
          \     fold:  $'S{lvl}' =~ rtorrent#config#get('syntax_nested_folding_enable'),
          \  },
          \  patterns:
          "\    Actual string's start & end + skip pattern
          \     [#{start: delim, end: delim, matchgroup: $'rtorrentStringDelimiter{lvl}'}]
          \   + [#{skip: s:escN((1 << lvl) - 1) .. '\_.'}]
          "\    Alternative end patterns outer string(s) end (no closing delimiter)
          \   + range(1, lvl - 1)->map({_, i -> #{end: [s:escN((1 << i-1)-1) .. '"', 'me=s-1']}})
          "\    End pattern: EOF without line-continuation
          \   + [#{excludenl: 1, end: '\%#=1$'}]
          \}

    let settings = a:modifier(nest, lvl, base)

    " Adjust the contained syntax groups to be correct nested ones:
    let settings.contains = rtorrent#nestedGroups(nestIN, settings.contains)

    call s:mkRegionWith(name, settings)
  endfor
endfunction"}}}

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
        exe 'syn match'   $'{prefix}Command{it.group}Eq' common $'+\<{it.cmd.pattern}\>+ display contains=rtorrentMethodKnownName'
        exe 'syn match'   $'{prefix}DollarCommand'       common $'+\<{it.cmd.pattern}\>+ display'
      endif
    endfor
    " Default highlight links for grouped commands
    for grp in grouped->keys()
      exe 'hi def link' $'{prefix}Command{grp}Eq' $'rtorrentCommand{grp}'
    endfor
  endfor
endfunction"}}}
function! s:mkArgs(prefix, nest, args) abort                             "{{{
  if empty(a:args)
    return ['rtorrentArgsEND']
  endif

  " restore cached
  let cached = s:state.lookupArgCache(a:prefix, a:args)
  if get(cached, 'found')
    call s:restoreCachedSyntax(cached)
    return [cached.name] + cached.needed
  endif

  " initialize new
  let name      = cached.name
  let strLevel  = get(a:nest, 'S', 1)
  let opts      = get(a:args, 0, {})
  let repeat    = get(opts, 'repeat', v:false)
  " optional hl group to highlight the region
  let highlight = get(get(opts, 'options', {}), 'highlight', v:none)
  let next      = a:args[1:]
  let semicolon = strLevel > 1 || (get(a:nest, 'P', 1) <= 1 && get(a:nest, 'D', 1) <= 1 && get(a:nest, 'F', 1) <= 1)

  let s:loaded_groups[name] = 1

  let nextArgs = []
  if !repeat && !empty(next)
    let nextArgs = s:mkArgs(a:prefix, a:nest, next)
  endif

  let nextgroup = repeat ? [name] : !empty(next) ? [nextArgs[0]] : ['rtorrentArgsEND']
  let nextgroup += ['rtorrentArgsEND']
  "let nextgroup += semicolon ? ['rtorrentSemicolon'] : []

  " start: "="
  " start: ","  (curly brace commas don't count as arguments)
  " end: EOL
  " end: "," (nextgroup = next method argument (normally))
  " end: ";"  (this matching should trigger the "nextgroup=rtorrentSemicolon" rule!)
  " skip: "\\\_."
  let patterns = [
        \ #{start: '=', matchgroup: 'rtorrentEq'},
        \ #{start: ',', matchgroup: 'rtorrentComma'},
        "\ \ #{start: '\\,', matchgroup: 'rtorrentComma'},
        \ #{skip: s:escN((1 << strLevel) - 1) .. '\_.'},
        \ #{end: [',', 'me=s-1'], matchgroup: 'rtorrentComma'},
        "\ #{end: ['\\,', 'me=s-1'], matchgroup: 'rtorrentComma'},
        \ ] +
        "\ XXX
        \ (v:true ? [#{end: ['}', 'me=s-1']}] : []) +
        \ (semicolon ? [#{end: [';', 'me=s-1'], matchgroup: 'rtorrentSemicolon'}] : []) +
        \ [#{end: '\%#=1$'}]

  let created = s:mkRegionWith(name, #{
          \ options: #{
          \   contained: 1,
          \   keepend: 1,
          \   extend: 0,
          \   transparent: empty(highlight),
          \   skipwhite: 1,
          \   skipnl: 1,
          \ },
          \ contains: rtorrent#nestedGroups(a:nest, get(opts, 'contains', [])),
          \ nextgroup: rtorrent#nestedGroups(a:nest, nextgroup),
          \ patterns: patterns,
          \ highlight: highlight,
          \})

  " In case ; is the first thing that matches, argument list is over and we
  " should avoid trying any nextgrop= matches anymore
  let endPAT = 'syn match ' .. name .. ' /;/ contained transparent extend contains=rtorrentSemicolon'
  exe endPAT
  let created ..= "\n" .. endPAT

  if !empty(highlight)
    exe 'hi def link' name rtorrent#nested(#{S: a:nest.S}, highlight)
  endif

  call s:state.putArgCache(name, created, nextArgs)
  return [name] + nextArgs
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
function! s:escN(n) abort                                                "{{{
  return a:n <= 0 ? '' : a:n == 1 ? '\\' : $'\\\{{{a:n}}}'
endfunction "}}}

" Arguments                                                               {{{1
" ArgsEND (no more arguments accepted)                                    {{{2
" NOTE: should be defined early, so that correct groups take priority!
" This is the same in all nested contexts. Highlights as error.
syn match rtorrentArgsEND display contained             /\S[^;]*/                     nextgroup=rtorrentArgsEND skipwhite
syn match rtorrentArgsEND display contained transparent /=/       contains=rtorrentEq nextgroup=rtorrentArgsEND skipwhite
syn match rtorrentArgsEND display contained transparent /;/       contains=rtorrentSemicolon
syn match rtorrentArgsEND display contained             /,.*/

" Type: time                                                              {{{2
" Time specification e.g. "hh:mm[:ss]".
"
" ...as recognized by (at least) "schedule="

syn match rtorrentTime          display contained transparent +\<\d\+:\d\+\>+             contains=rtorrentTimeHours
syn match rtorrentTime          display contained transparent +\<\d\+:\d\+:\d\+\>+        contains=rtorrentTimeHours

syn match rtorrentTimeSeconds   display contained +\d\++
syn match rtorrentTimeMinutes   display contained +\d\++
syn match rtorrentTimeMinutes   display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeSeconds
syn match rtorrentTimeHours     display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeMinutes
syn match rtorrentTimeDays      display contained +\d\+:+ contains=rtorrentTimeDelimiter nextgroup=rtorrentTimeHours
syn match rtorrentTimeDelimiter display contained +:+

" Type: interval                                                          {{{2
" time interval e.g. "[dd:]hh:mm[:ss]".
syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+\>+             contains=rtorrentTimeHours
syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+:\d\+\>+        contains=rtorrentTimeHours
syn match rtorrentInterval      display contained transparent +\<\d\+:\d\+:\d\+\>:\d\+\>+ contains=rtorrentTimeDays

" Type: bind_key                                                          {{{2
" keyboard key as a string
syn match   rtorrentStringKey       display contained +[!\x23-\x27)*+\x2d-\x3a\x3c-\x5b\x5d-\x7a|}~]\++ contains=rtorrentCtrlChar,rtorrentOctalKey extend

" XXX: does not account for string nesting
syn region  rtorrentStringKey       display contained oneline matchgroup=rtorrentStringDelimiter1 start=+"+ skip=+\\.+ end=+"+ contains=rtorrentCtrlChar,rtorrentOctalKey,rtorrentS1EscapeChar

" Type: method_type                                                       {{{2
" Types used in e.g. method.insert=: "simple", "string", "static", etc.
syn keyword rtorrentType            contained simple string const private value multi rlookup static nextgroup=rtorrentTypeDelimiter skipwhite
syn match   rtorrentTypeDelimiter   display contained "|" nextgroup=rtorrentType skipwhite

" Type: method_name                                                       {{{2
" When is an argument for e.g. method.set

syn match   rtorrentMethodNameArg   display contained +\<\h\k*\>+
syn match   rtorrentMethodNameArg   display contained +"\h\k*"+

" Commands                                                                {{{1
" [SPDF] ArgumentList:                                                    {{{2
"
" Syntax groups that all method arguments may always contain, reardless of
" type-specific configuration.
SynNested syn cluster rtorrentArgumentList contains=@rtorrentObjectList,rtorrentEscapeChar,rtorrentString

" [SPDF] ObjectsList:                                                     {{{2
" items found in method arguments (...), list elements {...}, ...
SynNested  syn cluster rtorrentObjectList
      \ contains=rtorrentContinueExtend
      \ contains=@rtorrentLiteral
      \ contains=rtorrentPD,rtorrentPP,rtorrentPF,rtorrentPC
      \ contains=rtorrentBeginDollarCommand

SynNestedS syn cluster rtorrentS{NEXTLEVEL}ArgumentList add=rtorrentS{SLEVEL}EscapeChar

" [SPDF] CommandEqList                                                    {{{2
" Populated later, when the method have been defined
SynNested  syn cluster rtorrentCommandEqList          contains=NONE

" [SPDF] DollarCommandList                                                {{{2
" Populated later, when the method have been defined
SynNested  syn cluster rtorrentDollarCommandList      contains=NONE

" [S   ] DollarCommand                                                    {{{2
"
" "$cmd=..." :: dollar begins a command eval interpolation.
"
" Next group starts method name & arguments.

SynNestedS syn region  rtorrent{NEST}BeginDollarCommand contained keepend extend transparent
      \ matchgroup=rtorrentDollar start=+\\\$+ start=+\$+ skip=+\\\_.+
      \ matchgroup=NONE end=+,+me=s-1 end=+}+me=s-1 excludenl end=+$+
      \ contains=@rtorrent{NEST}CommandEqList

SynNestedS syn region  rtorrent{NEST}BeginDollarCommand contained keepend extend transparent
      \ matchgroup=rtorrentDollar start=+"\\\$+ start=+"\$+ end=+"+
      \ contains=@rtorrent{NEST}CommandEqList

" Setup methods syntax per config                                         {{{2

" MethodKnownName: known method names (keywords) from generated
exe 'syn keyword rtorrentMethodKnownName contained' join(s:state.method_names(), ' ')

call s:mkCommands(s:state.commands())

" Group all subgroups in one list
SynNested syn cluster  rtorrentCommandEqList     add=rtorrent{NEST}Command.*Eq
SynNested syn cluster  rtorrentDollarCommandList add=rtorrent{NEST}DollarCommand.*

" Strings                                                                 {{{1
" [S    ] EscapeChar                                                      {{{
" NOTE: Important to define before nested string patterns.
SynNestedS syn match rtorrent{NEST}EscapeChar contained  +`[v|s:escN((1<<{SLEVEL})-1)|]\_.+
"}}}
" [S    ] String                                                          {{{
" standard (surrounded with quotation marks)
call s:mkNestedStrings('rtorrentString', '"', { nest, level, config -> config->extend(#{
      \ contains: config.contains + [ '@Spell', 'rtorrentContinue', 'rtorrentString' ],
      \ })})
"}}}
" [S    ] StringEval                                                      {{{
" with quotation marks and statement highlighting

" TODO allow extend?
call s:mkNestedStrings('rtorrentStringEval', '"', { nest, level, config -> config->extend(#{
      \ options: config.options->extend(#{transparent: 1}),
      \ contains: config.contains + ['@rtorrentArgumentList', '@rtorrentCommandEqList']
      \  + (level < s:state.nested.S ? ['rtorrentString'] : [])
      \ })})
"}}}

" Braces & Parentheses                                                    {{{1
" [SC   ] Curvy braces lists                                              {{{2
call s:mkNestedParens('C', '{', '}', ['rtorrentCurlyItem'])

" [SPDF ] CurlyItem                                                       {{{2
" Transparent region that matches each item of the curly list in sequence
SynNested syn region rtorrentCurlyItem contained extend keepend transparent
      \ start=+[^}[:space:]]+rs=s-1
      \ matchgroup=rtorrentComma end=+,+
      \ matchgroup=NONE end=+}+me=s-1 end=+\%#=1$+
      \ contains=@rtorrentObjectList,@rtorrentCommandEqList,rtorrentString
      \ skipwhite nextgroup=rtorrent{NEST}CurlyItem
" }}}2
" [SP   ] Single parentheses                                              {{{2
call s:mkNestedParens('P', '(', ')', ['@rtorrentObjectList', '@rtorrentCommandEqList'])

" [DP   ] Double parentheses                                              {{{2
" Note that "(( ... ), ... )" (or variations) aren't valid constructs, so
" we do not need to care about matching "((" with "))"
call s:mkNestedParens('D', '((', '))', ['@rtorrentObjectList', '@rtorrentCommandEqList'])

" [SF   ] Function wrapping                                               {{{2
" The lookahead is to prevent the region beginning in a "{(...), ...}".
call s:mkNestedParens('F', '\%#=1{(\ze\v%(\_[^()]*\)[^}])@500!', ')}', ['@rtorrentObjectList', '@rtorrentCommandEqList'])

" High priority                                                           {{{1
" Separators:                                                             {{{2
syn match   rtorrentEq              display contained "="
syn match   rtorrentComma           display contained ","
syn match   rtorrentSemicolon       display contained +;+
" Continuations:                                                          {{{2
syn match   rtorrentContinue        contained        "\\$\n"
syn match   rtorrentContinueExtend  contained extend "\\$\n"

" :syn sync ... (speed)                                                   {{{1

"syn sync fromstart

syn sync minlines=1 maxlines=50 linebreaks=0

syn sync linecont +\\$+

" sync point at the beginning of lines that begin a statement or are empty
" sync at top-level statements only, for correct nested highlights

syn sync match  rtorrentSyncTOP grouphere rtorrentStatement +^\s*\ze\h+
syn sync match  rtorrentSyncTOP grouphere rtorrentComment   +^\s*\ze#+

syn sync region rtorrentSyncTOP start=+^\s*\h+ start=+^\s*[^#]$+ skip=+\\$\n+ end=+\%#=1$+

syn sync match  rtorrentSyncLineClear +^$+    nextgroup=rtorrentSyncTOP,rtorrentSyncLineClear
syn sync match  rtorrentSyncLineClear +\\$\n+ nextgroup=rtorrentSyncTOP,rtorrentSyncLineClear

" :hi def ...                                                             {{{1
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
hi def link rtorrentType               PreProc
hi def link rtorrentTypeDelimiter      StringDelimiter
hi def link rtorrentStringKey          Character
hi def link rtorrentEscapeChar         StringDelimiter

hi def link rtorrentDollar             Special
hi def link rtorrentMethodNameArg      Identifier
hi def link rtorrentMethodScope        Type
hi def link rtorrentDot                Operator
hi def link rtorrentEq                 Operator
hi def link rtorrentComma              Delimiter
hi def link rtorrentSemicolon          Delimiter
hi def link rtorrentContinue           rtorrentEscapeChar
hi def link rtorrentContinueExtend     rtorrentContinue

" Cmd eval + interpolation "$cmd=..."
SynNested hi def link rtorrentBeginDollarCommand rtorrentDollar
SynNested hi def link rtorrentDollarCommand      rtorrentDollar

" Cmd names (cmd groups)
hi def link rtorrentCommandCore        Operator
hi def link rtorrentCommandArgument    PreProc
hi def link rtorrentCommandDefault     Normal
hi def link rtorrentMethodKnownName    Type
hi def link rtorrentCommand            Identifier

" Default highlight of the command name in different (defined) cmd groups.
for k in s:state.cmd_groups->keys()
  exe 'hi def link rtorrentCommand' .. k 'rtorrentCommand'
endfor

" Arguments
hi def link rtorrentArgsEND ErrorMsg

" Nested strings                                                          {{{2
SynNestedS hi def link rtorrentS{SLEVEL}String     rtorrentString{SLEVEL}
SynNestedS hi def link rtorrentS{SLEVEL}StringBare rtorrentStringNoQuotes{SLEVEL}
SynNestedS hi def link rtorrentS{SLEVEL}EscapeChar rtorrentEscapeChar{SLEVEL}
call rtorrent#hldefine('rtorrentString',          rtorrent#config#get('syntax_strings_highlight'),          s:state.nested.S)
call rtorrent#hldefine('rtorrentStringNoQuotes',  rtorrent#config#get('syntax_strings_highlight_unquoted'), s:state.nested.S, {i -> #{linksto: $'rtorrentString{i}'}})
call rtorrent#hldefine('rtorrentStringDelimiter', rtorrent#config#get('syntax_strings_highlight_delim'),    s:state.nested.S, {i -> #{linksto: $'rtorrentString{i}'}})
call rtorrent#hldefine('rtorrentEscapeChar',      rtorrent#config#get('syntax_strings_highlight_charesc'),  s:state.nested.S, {i -> #{linksto: 'rtorrentEscapeChar'}})

" Braces/parentheses                                                      {{{2
call rtorrent#hldefine('rtorrentPCDelimiter',     rtorrent#config#get('syntax_nested_braces_hl'),           s:state.nested.C)
call rtorrent#hldefine('rtorrentPPDelimiter',     rtorrent#config#get('syntax_nested_parens_hl'),           s:state.nested.P)
call rtorrent#hldefine('rtorrentPDDelimiter',     rtorrent#config#get('syntax_nested_dparens_hl'),          s:state.nested.D)
call rtorrent#hldefine('rtorrentPFDelimiter',     rtorrent#config#get('syntax_nested_flist_hl'),            s:state.nested.F)

" Set b:current_syntax                                                    {{{1
let b:current_syntax = 'rtorrent'

" Restore variables                                                       {{{1
delcommand SynNested
delcommand SynNestedS
let &cpoptions = s:cpo_save
unlet s:cpo_save
