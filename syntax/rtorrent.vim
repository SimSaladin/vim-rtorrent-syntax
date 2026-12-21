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

" State init                                                              {{{1
let s:state = rtorrent#init_syn_state()

" Groups that have variants for different nested levels, e.g. rtorrentCommand -> rtorrentS1Command
let s:state['nested_groups'] = join([
      \ 'Command\%(\|Eq\|DollarEq\)',
      \ 'DollarCommand',
      \ 'ArgumentList',
      \], '\|')

let s:state['nested_groups_string_only'] = join([
      \ 'ObjectList',
      \ 'P[PDFC]',
      \ 'String\%(\|Eval\|Bare\)',
      \ 'EscapeChar',
      \], '\|')

" Utilities                                                               {{{1
function! s:mkNestedParens(type, start, end, contains, ext = '') abort   "{{{
  let name     = $'rtorrentP{a:type}'
  let limit    = s:state.nested[a:type]
  let contains = a:contains + (limit > 1 ? [name] : [])
  for nest in rtorrent#nestrange(a:type)
    let lvl = get(nest, a:type, 1)
    execute 'syn region' rtorrent#nested(nest, name) 'contained keepend extend transparent'
          \ lvl == 1 ? 'fold' : ''
          \ $'contains={join(rtorrent#nestedGroups(nest->extend({a:type: lvl + 1}), contains), ',')}'
          \ 'excludenl end=+$+'
          \ $'matchgroup={name}Delimiter{lvl}'
          \ type(a:start) == v:t_list ? join(a:start, ' ') : $'start="{a:start}"'
          \ 'skip=+\\\_.+'
          \ $'end="{a:end}"'
          \ a:ext
  endfor
endfunction"}}}
function! s:mkNestedStrings(base, args = {}) abort                       "{{{
  let limit = s:state.nested.S
  let options = get(a:args, 'options', [])
  for nest in rtorrent#nestrange('S')
    let lvl        = get(nest, 'S')
    let group      = rtorrent#nested(nest, a:base)
    let matchgroup = rtorrent#GetProp(lvl, a:args, 'matchgroup', '')
    let contains   = rtorrent#GetProp(lvl, a:args, 'contains', [])
    let delim      = lvl <= 1 ? '"' : $'\\\{{{(1<<(lvl-1))-1}}}"'
    call extend(nest, #{S: lvl + 1})
    " Alternative end patterns: EOF without line-continuation,
    " outer string(s) end (no closing delimiter)
    let patterns = range(1, lvl - 1)->map({_, i -> i <= 1 ? 'end=+"+me=s-1' : $'end=+\\\{{{(1<<(i-1))-1}}}"+me=s-1' })
    execute 'syn region' group join(options, ' ')
          \ 'matchgroup=NONE excludenl end=+$+'
          \ join(patterns, ' ')
          \ $'matchgroup={matchgroup} start=+{delim}+ excludenl end=+{delim}+'
          \ $'skip=+\\\{{{(1<<lvl)-1}}}\_.+'
          \ 'contains=' .. join(rtorrent#nestedGroups(nest, contains), ',')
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
    let prefix = rtorrent#nested(nest)
    let iter = [$'{prefix}Args1']
    let ngroups = groups[prefix]
    for [n, x] in items(ngroups)
      if n !=# $'{prefix}Args1'
        let iter += [n]
      endif
    endfor
    for nextgroup in iter
      let common = $'contained skipwhite nextgroup={nextgroup}'
      for x in ngroups[nextgroup]
        let group = get(x, 'group', '')
        if !get(x, 'regex', 0)
          exe 'syn keyword' $'{prefix}Command{group}Eq'common x.pattern
          exe 'syn keyword' $'{prefix}CommandDollarEq' common x.pattern
        else
          exe 'syn match'   $'{prefix}Command{group}Eq'common $'/\<{x.pattern}\ze[=,)\\[:space:]]/  transparent contains=rtorrentMethodKnownName'
          exe 'syn match'   $'{prefix}CommandDollarEq' common $'/\<{x.pattern}\ze[=\\[:space:]]/'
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
  let name = s:state.lookupArgCache(prefix, a:args)
  if !empty(name)
    return name
  endif
  let name = s:state.putArgCache(prefix, a:args)
  let opts      = get(a:args, 0, {})
  let next      = a:args[1:]
  let repeat    = get(opts, 'repeat', v:false)
  let contains  = get(opts, 'contains', [])
  let nextgroup = (repeat ? [name] : !empty(next) ? [s:mkArgs(a:nest, next)] : []) + ['rtorrentCommandEnd']
  let sl        = get(a:nest, 'S', 1)

  " start @ "="
  let patterns = ['matchgroup=rtorrentEq start=+=+']

  " start @ "," - curly brace commas don't count as arguments
  let patterns += get(a:nest, 'C', 1) <= 1 ? ['matchgroup=rtorrentDelimiter start=+,+'] : []
  let patterns += [$'skip=+{s:escN((1<<sl)-1)}\_.+']

  " end   @ ";"
  if get(a:nest, 'S', 1) > 1 || (get(a:nest, 'P', 1) <= 1 && get(a:nest, 'D', 1) <= 1 && get(a:nest, 'F', 1) <= 1)
    let patterns += ['matchgroup=NONE end=+;+me=s-1']
  endif

  " end @ EOL / ","
  let patterns += ['matchgroup=NONE excludenl end=+$+ end=+,+me=s-1']

  execute 'syn region' name 'contained transparent keepend skipwhite'
        \ !empty(contains) ? $'contains={join(rtorrent#nestedGroups(a:nest, contains), ',')}' : ''
        \ !empty(nextgroup) ? $'nextgroup={join(rtorrent#nestedGroups(a:nest, nextgroup), ',')}' : ''
        \ join(patterns, ' ')
  execute 'syn match' name '/;/' 'contained transparent contains=rtorrentCommandEnd'
  return name
endfunction"}}}

" highlight in vim: syn keyword vimSyntax SynNested skipwhite nextgroup=vimSyntax
com! -nargs=* SynNested  call s:run_nested(<q-args>)
com! -nargs=* SynNestedS call s:run_nested_string(<q-args>)

function! s:run_nested(args) abort                                       "{{{
  let [_0, syncmd, group, tail; _] = matchlist(a:args, '^\(.\{-}\) \(rtorrent\S*\) \(.*\)')
  let opts = []
  let mopts = {}
  for opt in tail->split(' ')
    if opt =~# '^\(contains\|nextgroup\|add\|remove\)='
      let [_, k, v; _] = matchlist(opt, '^\(\S\{-}\)=\(.*\)')
      let mopts[k] = v->split(',')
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
          \ SLEVEL: nest.S,
          \ NEXTLEVEL: nest.S + 1,
          \ DELIM: s:escN((1<<(nest.S-1))-1) .. '"',
          \ CHARESC: $'{s:escN((1<<nest.S)-1)}.',
          \}
    let cmd = a:args
    for [k, v] in subs->items()
      let cmd = substitute(cmd, '{' .. k .. '}', escape(v, '\'), 'g')
    endfor
    exe cmd
  endfor
endfunction"}}}

" EscapeChar: escaped character inside string literal                     {{{1
" Important to define before nested string patterns.
for level in range(1, s:state.nested.S)
  exe 'syn match' $'rtorrentS{level}EscapeChar +{s:escN((1<<level)-1)}\_.+ contained display'
endfor

" StringBare: Strings that are not surrounded by quote delimiters.        {{{1
" In e.g. list elements: "{ str1, str2, ... }"
" or method arguments: "print=(string.length, str)"
let escapeGroups = ''
let skipPatterns = ''
for level in range(1, s:state.nested.S)
  let esc = s:escN((1<<level)-1)
  let escapeGroups ..= $'rtorrentS{level}EscapeChar,'
  let skipPatterns = $'{esc}\_.' .. (empty(skipPatterns) ? '' : '\|') .. skipPatterns
  let pat = '[^{(,[:space:]"]'
  exe 'syn region' rtorrent#nested(#{S: level}, 'rtorrentStringBare')
        \ 'contained keepend oneline'
        \ $'contains={escapeGroups},rtorrentCtrlChar'
        \ $'start=+{pat}+rs=s-1 skip=+{skipPatterns}+'
        \ 'excludenl end=+$+'
        \ 'end=+,+me=s-1'
        \ 'end=+;+me=s-1'
endfor

" String: Strings (nested) that do not contain commands                   {{{1
call s:mkNestedStrings('rtorrentString', #{
      \ options: ['contained keepend extend fold'],
      \ matchgroup: {_, lvl -> $'rtorrentStringDelimiter{lvl}'},
      \ contains: {_, lvl -> ['@Spell', 'rtorrentContinue', 'rtorrentString', 'rtorrentDollarCommand']
      \   + map(range(1, lvl), {_, x -> $'rtorrentS{x}EscapeChar' })
      \ }})

" StringEval: Strings (nested) that contain statements                    {{{1
call s:mkNestedStrings('rtorrentStringEval', #{
      \ options: ['contained keepend extend fold transparent'],
      \ matchgroup: {_, lvl -> $'rtorrentStringDelimiter{lvl}'},
      \ contains: { _, lvl -> ['@rtorrentCommandEqList', '@rtorrentObjectList', '@rtorrentArgumentList', '@rtorrentLiteral']
      \   + map(range(1, lvl), {_, x -> $'rtorrentS{x}EscapeChar' })
      \   + (lvl < s:state.nested.S ? ['rtorrentString'] : [])
      \}})

" Braces & Parentheses                                                    {{{1

" "{ ... }" :: Curly braces/list

call s:mkNestedParens('C', '{', '}', ['@rtorrentObjectList', '@rtorrentCommandEqList', 'rtorrentString', 'rtorrentStringBare'])

" "( <cmd>[, <arg>...] )" :: single parentheses/command eval

call s:mkNestedParens('P', '(', ')', ['@rtorrentObjectList', '@rtorrentCommandEqList'])

" "{( ... )}" :: function list

" The lookahead in start= is to avoid matching (some instances of) "{(...), ...}"
" ie. parentheses '()' nested inside braces '{}'
call s:mkNestedParens('F', '{(\ze\v%(\_[[:space:][:keyword:],\\"]*\)[^}])@!', ')}', ['@rtorrentObjectList', '@rtorrentCommandEqList'])

" "((<command>[, <args>...]))" :: double parens/deferred command

call s:mkNestedParens('D', '((\ze\v%(\_[[:space:][:keyword:],\\"]*\)[^)])@!', '))', ['@rtorrentObjectList', '@rtorrentCommandEqList'])

" Commands                                                                {{{1

" ArgumentList (cluster)
" List of syntax groups that command arguments always contain.
" In particular in addition to method-specific config.
SynNested  syn cluster rtorrentArgumentList             contains=rtorrentContinueExtend,rtorrentEscapeChar,rtorrentDelimiter,rtorrentPP,rtorrentPD,rtorrentPF,rtorrentPC,rtorrentDollarCommand
SynNestedS syn cluster rtorrentS{NEXTLEVEL}ArgumentList add=rtorrentS{SLEVEL}EscapeChar

" ObjectsList (cluster)
SynNested  syn cluster rtorrentObjectList               contains=rtorrentContinue,rtorrentDelimiter,rtorrentPP,rtorrentPD,rtorrentPF,rtorrentPC

" Command*List (clusters)
SynNested  syn cluster rtorrentCommandEqList            contains=rtorrentCommandEq
SynNested  syn cluster rtorrentCommandDollarEqList      contains=rtorrentCommandDollarEq

" "$cmd=..." :: dollar begins a command eval interpolation. Next group starts
" method name & arguments.
SynNested  syn match   rtorrentDollarCommand display contained /\$\s*\</ nextgroup=@rtorrentCommandDollarEqList skipwhite

" Create syntax rules
call rtorrent#methods#load()

" Known commands & arguments
exe 'syn keyword rtorrentMethodKnownName contained containedin=rtorrentMethodName' join(s:state.method_names(), ' ')
syn match rtorrentMethodName  display contained +\<\h\k*+   contains=rtorrentMethodScope
syn match rtorrentMethodScope display contained +\<\h\k*\.+ contains=rtorrentDot
syn match rtorrentDot         display contained +\.+
call s:mkCommands(s:state.commands())

" Group all subgroups in one list
SynNested  syn cluster rtorrentCommandEqList add=rtorrent{NEST}Command[ABC].*Eq

" Arguments: StringKey                                                    {{{2
" keyboard key as a string
syn match   rtorrentStringKey       contained +[!\x23-\x27)*+\x2d-\x3a\x3c-\x5b\x5d-\x7a|}~]\++ contains=rtorrentCtrlChar,rtorrentOctalKey extend

" XXX: does not account for string nesting
syn region  rtorrentStringKey       display contained oneline matchgroup=rtorrentStringDelimiter1 start=+"+ skip=+\\.+ end=+"+ contains=rtorrentCtrlChar,rtorrentOctalKey,rtorrentS1EscapeChar

" Arguments: Type                                                         {{{2
" Types used in e.g. method.insert=: "simple", "string", "static", etc.
syn keyword rtorrentType            contained simple string const private value multi rlookup static nextgroup=rtorrentTypeDelimiter skipwhite
syn match   rtorrentTypeDelimiter   display contained "|" nextgroup=rtorrentType skipwhite

" Arguments: method_name                                                  {{{2
" When is an argument for e.g. method.set
syn match   rtorrentMethodNameArg   display contained +\<\h\k*\>+
syn match   rtorrentMethodNameArg   display contained +"\h\k*"+

" Operators & Delimiters                                                  {{{2
" These should be defined fairly late for sufficient priority
syn match   rtorrentEq              display contained "="
syn match   rtorrentDelimiter       display contained ","
syn match   rtorrentDelimiter       display contained ";"
syn match   rtorrentCommandEnd      display contained +;+

syn match   rtorrentContinue        contained        "\\\n"he=e-1
syn match   rtorrentContinueExtend  contained extend "\\\n"he=e-1

" TOPLEVEL                                                                {{{1
" Statement                                                               {{{2
" Transparent syntax item for one top-level statement E.g.  "foo = bar\..."
syn region  rtorrentStatement       fold keepend transparent start=+^\h+rs=s-1 skip=+\\\n+ excludenl end=+$+ contains=@rtorrentCommandTOP,@NoSpell
syn cluster rtorrentCommandTOP      contains=@rtorrentS1CommandEqList

" Comments                                                                {{{2
syn cluster rtorrentCommentGroup    contains=rtorrentTodo,@Spell
syn region  rtorrentComment         fold keepend start=+^\s*#+rs=e-1 skip=+\n\s*#+ excludenl end=+$+ contains=@rtorrentCommentGroup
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
hi def link rtorrentMethodNameArg      Identifier
hi def link rtorrentType               Type
hi def link rtorrentTypeDelimiter      Operator
hi def link rtorrentTimeDelimiter      Operator
hi def link rtorrentMethodScope        Type
hi def link rtorrentDot                Operator
hi def link rtorrentContinue         rtorrentDelimiter
hi def link rtorrentDelimiter        Delimiter
hi def link rtorrentEq               Operator
hi def link rtorrentStringKey        Character
hi def link rtorrentEscapeChar       StringDelimiter

hi def link rtorrentCommandEnd rtorrentDelimiter
hi def link rtorrentContinueExtend rtorrentContinue

" Commands
hi def link rtorrentCommandArgument  PreProc

" "cmd=..."
" "cmd,..."
SynNested hi def link rtorrentCommandEq rtorrentMethodKnownName
" "$cmd=..."
SynNested hi def link rtorrentCommandDollarEq rtorrentDollarMethod
SynNested hi def link rtorrentDollarCommand   rtorrentDollarMethod

" Arguments
SynNested hi def link rtorrent{NEST}CommandArgumentEq rtorrentCommandArgument

" Nested strings
SynNestedS hi def link rtorrentS{SLEVEL}String     rtorrentString{SLEVEL}
SynNestedS hi def link rtorrentS{SLEVEL}StringBare rtorrentStringNoQuotes{SLEVEL}
SynNestedS hi def link rtorrentS{SLEVEL}EscapeChar rtorrentEscapeChar{SLEVEL}
call rtorrent#hldefine('rtorrentString',          rtorrent#syntax_strings_highlight,          s:state.nested.S)
call rtorrent#hldefine('rtorrentStringNoQuotes',  rtorrent#syntax_strings_highlight_unquoted, s:state.nested.S, {i -> #{linksto: $'rtorrentString{i}'}})
call rtorrent#hldefine('rtorrentStringDelimiter', rtorrent#syntax_strings_highlight_delim,    s:state.nested.S, {i -> #{linksto: $'rtorrentString{i}'}})
call rtorrent#hldefine('rtorrentEscapeChar',      rtorrent#syntax_strings_highlight_charesc,  s:state.nested.S, {i -> #{linksto: 'rtorrentEscapeChar'}})

" Braces/parentheses
call rtorrent#hldefine('rtorrentPCDelimiter',     rtorrent#syntax_nested_braces_hl,           s:state.nested.C)
call rtorrent#hldefine('rtorrentPPDelimiter',     rtorrent#syntax_nested_parens_hl,           s:state.nested.P)
call rtorrent#hldefine('rtorrentPDDelimiter',     rtorrent#syntax_nested_dparens_hl,          s:state.nested.D)
call rtorrent#hldefine('rtorrentPFDelimiter',     rtorrent#syntax_nested_flist_hl,            s:state.nested.F)

" Synchronizing (speed)                                                   {{{1
syn sync minlines=2
syn sync maxlines=25
syn sync linebreaks=1
syn sync linecont +\\$+

" sync point at the beginning of lines that begin a statement or are empty
" sync at top-level statements only, for correct nested highlights
syn sync match  rtorrentSync grouphere rtorrentStatement +^\ze\h+
" sync point at the beginning of comment lines
syn sync match  rtorrentSync grouphere rtorrentComment +^\ze\s*#+
syn sync match  rtorrentSync grouphere NONE +^$+

syn sync region rtorrentSync start=+^\h+ skip=+\\\n\|^\s+ excludenl end=+$+
syn sync region rtorrentSync start=+((+ skip=+\\\n+ end=+))+
syn sync region rtorrentSync start=+{(+ skip=+\\\n+ end=+)}+

" Set b:current_syntax                                                    {{{1
let b:current_syntax = 'rtorrent'
" Restore variables                                                       {{{1
delcommand SynNested
delcommand SynNestedS
let &cpoptions = s:cpo_save
unlet s:cpo_save
