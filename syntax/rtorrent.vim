" ==============================================================================
" Vim syntax file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" ==============================================================================
scriptencoding utf-8
"
"  <url:vimscript:syn match vimSyntax /Nested\\%(\\s\\+-\\S*\\)*\\%(\\s*\\n\\s*\\\\\\)\\?/ skipwhite skipnl nextgroup=vimSyntax,vimHighlight>
"                                  highlight for custom commands in this file.
" Notes:                                                                  {{{
"
"  "{ ... }"  :: Curly braces (list)             :: nested S,C
"  "( ... )"  :: Single parens (eval)            :: nested S,P
" "(( ... ))" :: Double parentheses (defer eval) :: nested S,D
" "{( ... )}" :: Function lists                  :: nested S,F
"
" :Nested
"    Run an arbitrary ex command for each of the enabled STRING nestings.
"
"    Recognizes leading "-scope:var=value" as config options:
"
"    "-each:{VAR}={EXPR}"  Evaluate {EXPR} once, and repeat once per each entry in the list returned.
"                          The command interpolated with the variable {VAR} set to the active iteration
"                          value.
"    "-auto-groups"  Automatically rename non-prefix groups into active
"                    prefix.
"
"    "-range=PCDF"   Select all prefixes
"
"    "-range=S"      Select only S1..Sn
"
"    "-VAR=VALUE"    any variable not otherwise recognized becomes available
"                    for {VAR} substitutions.
"
"    Does pattern replacement for the whole command like so:
"
"      "{SLEVEL}"  Selected nesting (strings) level (number)
"
"   "{NEXTLEVEL}"  next nesting (strings) level (number), e.g. SLEVEL+1
"
"        "{NEST}"  The infix string for syntax group names at the selected
"                  level: "rtorrent{NEST}FooBar" becomes "rtorrentS1FooBar"
"                  and so on.
"
"     "[v|...|]"  replaced by the result of eval()'ing the string contained
"}}}
" Check for existing syntax                                               {{{1
if exists('b:current_syntax')
  finish
endif

" Reset and save compatible                                               {{{1
let s:cpo_save = &cpoptions
set cpoptions&vim
"}}}1
" State & Configuration                                                   {{{1
let s:state = rtorrent#_get_state()

let s:cache = rtorrent#syntax#newcache(s:state)

let b:rtorrent_syncache = s:cache

" Groups that have variants for different nested levels, e.g. rtorrentCommand -> rtorrentS1Command
let s:state['nested_groups'] = join([
      \'ArgumentList',
      \'ObjectList',
      \'DollarCommand',
      \'Command[A-Z][A-Za-z]*',
      \'CurlyItem',
      \], '\|')

" Groups which only have variants for "S?" and no "S?C?", "S?P?" etc.
let s:state['nested_groups_string_only'] = join([
      \'EscapeChar',
      \'String',
      \'StringEval',
      \'P[PDFC]',
      \'BeginDollarCommand',
      \], '\|')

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
"
" Transparent syntax item for one top-level statement
"
" E.g. "foo = bar\..."
"
" FIXME should probably just be the first contained ".*CommandEq" region.

syn region  rtorrentStatement transparent keepend fold
      \ start=+^\s*\h+rs=s skip=+\\$\n+ end=+\%#=1$+
      \ contains=@rtorrentCommandTOP,@NoSpell

syn cluster rtorrentCommandTOP contains=@rtorrentS1CommandEqList

" Literals (simple values)                                                {{{1

syn cluster rtorrentLiteral contains=rtorrentBool,rtorrentNumber,rtorrentSize,rtorrentCtrlChar

" Booleans:                                                               {{{2
syn keyword rtorrentBool     contained true false yes no on off enable disable

" Number AND Size: E.g. "123", "-123", "1.23G", "1200K", ...              {{{2
syn match   rtorrentNumber   display contained "-\?\<\d\+\%(\.\d\+\)\?"
syn match   rtorrentSize     display contained "\c\<\d\+[KMG]\>" contains=rtorrentUnit
syn match   rtorrentUnit     display contained "\a\+"

" CtrlChar: Control characters e.g. "^Q", "^A".                           {{{2
syn match   rtorrentCtrlChar display contained +\^[\x21-\x2b\x2d-\x3a\x3c-\x5b\x5d-\x7e]+

" OctalKey: For binding special keys                                      {{{2
" Special keys can be bound by their 4-digit octal code. E.g. "5424".

syn match   rtorrentOctalKey display contained +\<\o\{4}\>+

" Internal utilities                                                      {{{1
function! s:run(args) abort                                              "{{{

  " Extract option flags: -SCOPE:VAR=VALUE -> ['SCOPE','VAR','VALUE']
  let [_0, opts, cmd, argsN; _] = matchlist(a:args, '^\v(%(\s*\-+\S+)*)\s*(.{-}) (.*)')
  let each = []
  let vars = {}
  let opts = split(opts, ' ')->map({_,s -> matchlist(s, '^\v-+%((%(\w|[-_])+)\:)?(%(\w|[_-])+)%(\=(.*))?$')[1:3]})
  for [scope, k, v] in opts
    if scope ==# 'each'
      let each += [#{var: k, expr: v}]
    else
      let vars[k] = v
    endif
  endfor
  if empty(each)
    let items = [{}]
  else
    let iter   = each[0]
    let values = eval(iter.expr)
    let items  = values->copy()->map({_,x -> {iter.var: x}})
    " TODO only the first each option has an effect
  endif

  for nest in rtorrent#nestrange(get(vars, 'range', '')->split('\zs'))
    for it in items
      let subs = extend(#{
            \ nest: nest,
            \ prefix: rtorrent#nested(nest),
            \ NEST: rtorrent#nested(nest)[8:],
            \ SLEVEL: nest.S,
            \ NEXTLEVEL: nest.S + 1,
            \ P: get(nest, 'P'),
            \ D: get(nest, 'D'),
            \ }, vars)->extend(it)
      let [here, subs] = s:applysubs(cmd, argsN, subs)
      if exists('vars["auto-groups"]')
        let here = s:transformGroups(here, nest)
      endif
      call s:run_closure(here, subs)
    endfor
  endfor
endfunction "}}}

function! s:applysubs(cmd, x, subs) abort                                "{{{
  let subs = []
  let x    = a:x
  let xnew = ''
  " Replace {...} expressions
  while !empty(x)
    let match = matchlist(x, '^\v(\_.{-})\{([^}]+)\}')
    if empty(match)
      break
    endif
    let [m, pre, v; _] = match
    let val = get(a:subs, v, exists($'a:subs.{v}') ? eval($'a:subs.{v}') : empty(v) ? '' : eval(v))
    if type(val) > 1
      let pos   = len(subs)
      let subs += [val]
      let val   = $'(SUBS[{pos}])' " val
    endif
    let xnew ..= pre .. val
    let x      = x[len(m):]
  endwhile

  " Replace [v|...|] expressions
  let x    = xnew .. x
  let xnew = ''
  while !empty(x)
    let match = matchlist(x, '^\v(\_.{-})\[v\|(.{-})\|\]')
    if empty(match)
      break
    endif
    let [m, pre, v; _] = match
    let xnew ..= pre .. eval(v)
    let x      = x[len(m):]
  endwhile
  return (a:cmd .. ' ' .. xnew .. x, subs)
endfunction "}}}

function! s:run_closure(script, subs) abort                              "{{{
  let SUBS = a:subs
  lockvar SUBS
  execute a:script
endfunction "}}}

function! s:transformGroups(argsN, nest) abort                           "{{{
  let optsl = []
  let optsm = {}
  for opt in a:argsN->split(' ')
    if opt =~# '^\(contains\|nextgroup\|add\|remove\)='
      let [_, k, v; _] = matchlist(opt, '^\(\S\{-}\)=\(.*\)')
      let optsm[k] = get(optsm, k, []) + v->split(',')
    else
      let optsl += [opt]
    endif
  endfor
  return join(rtorrent#nestedGroups(a:nest, optsl)
        \ + optsm->items()->map({_,x -> $'{x[0]}={join(rtorrent#nestedGroups(a:nest, x[1]),',')}'}), ' ')
endfunction"}}}

function! s:mkNestedParens(name, type, start, end, contains) abort       "{{{
  let cmds = []
  let name = a:name .. a:type
  for nest in rtorrent#nestrange(a:type)
    let level    = get(nest, a:type, 1)
    let inner    = extendnew(nest, {a:type: level + 1})
    let settings = #{
          \  contains: rtorrent#nestedGroups(inner, a:contains),
          \  patterns: [
          \    #{start: a:start, skip: '\\\_.', end: a:end, matchgroup: $'{name}Delimiter{level}'},
          \    #{excludenl: 1, end: '\%#=1$'}],
          \  options: #{contained: 1, transparent: 1, keepend: 1, extend: 1,
          \    fold: $'{a:type}{level}' =~ rtorrent#config#get('syntax_nested_folding_enable'),
          \}}
    let region = rtorrent#syntax#region(rtorrent#nested(nest, name), settings)
    let cmds += [region]
  endfor
  return cmds
endfunction"}}}

function! s:mkNestedStrings(name, delim, modifier) abort                 "{{{
  let cmds = []
  for nest in rtorrent#nestrange('S')
    let level    = get(nest, 'S')
    let nestIN   = extendnew(nest, #{S: level + 1})
    let name     = rtorrent#nested(nest, a:name)
    let delim    = rtorrent#syntax#slashes((1 << level - 1) - 1) .. a:delim
    let settings = #{
          "\ Contain the char escape sequences for this level and outer ones
          \  contains: map(range(1, level), {_, x -> $'rtorrentS{x}EscapeChar'}),
          \  options: #{contained: 1, keepend: 1, extend: 1},
          \  patterns: [
          \   #{start: delim, end: delim, matchgroup: $'rtorrentStringDelimiter{level}'},
          \   #{skip: rtorrent#syntax#slashes((1 << level) - 1) .. '\_.'}
          \]
          "\    Alternative end patterns outer string(s) end (no closing delimiter)
          \+ range(1, level - 1)->map({_, i -> #{end: (rtorrent#syntax#slashes((1 << i-1)-1) .. '"', 'me=s-1')}})
          "\    End at EOF without line-continuation
          \+ [#{excludenl: 1, end: '\%#=1$'}]}
    let settings = a:modifier(nest, level, settings)
    " Fold when user config has a pattern that matches
    let settings.options['fold'] = $'S{level}' =~ rtorrent#config#get('syntax_nested_folding_enable')
    " Adjust the contained syntax groups to be correct nested ones:
    let settings.contains = rtorrent#nestedGroups(nestIN, settings.contains)
    let cmds += [rtorrent#syntax#region(name, settings)]
  endfor
  return cmds
endfunction"}}}

"}}}1

com! -nargs=* Nested     call s:run(<q-args>)

" Argument types                                                          {{{1
" Type: time                                                              {{{2
"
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
"}}}1
"
" ArgumentList                                                            {{{1
" Syntax groups that all method arguments may always contain, reardless of
" type-specific configuration. [SPDF]

Nested -range=CPDF -auto-groups syn cluster rtorrentArgumentList
      \ contains=@rtorrentObjectList
      \ contains=rtorrentEscapeChar
      \ contains=rtorrentString

" Include the escape character sequence of the containing string in a string
" that's nested inside a string.
Nested -range=S syn cluster rtorrentS{NEXTLEVEL}ArgumentList add=rtorrentS{SLEVEL}EscapeChar

"}}}1

" ObjectList                                                              {{{1
" Items found in method arguments (...), list elements {...}, .... [SPDF]

Nested -range=CPDF -auto-groups syn cluster rtorrentObjectList
      \ contains=@rtorrentLiteral
      \ contains=rtorrentContinueExtend
      \ contains=rtorrentPD,rtorrentPP,rtorrentPF,rtorrentPC
      \ contains=rtorrentBeginDollarCommand

"}}}1
"
" CommandEqList: invoking cmd as "cmd = ...".                             {{{1
"
" (SPDF) The collection of syntax groups for commands.
"
" Note: Populated later, when the method have been defined.
"
Nested -range=CPDF -auto-groups  syn cluster rtorrentCommandEqList          contains=NONE
"}}}1
" DollarCommandList: invoking cmd for interpolation: "$cmd = ...".        {{{1
"
" (SPDF) The collection of syntax groups for commands.
"
" Note: Populated later, when the method have been defined.

Nested -range=CPDF -auto-groups  syn cluster rtorrentDollarCommandList      contains=NONE
"}}}1
" ArgsEND (no more arguments accepted)                                    {{{1

" NOTE: should be defined early, so that correct groups take priority!
" This is the same in all nested contexts. Highlights as error.

syn match rtorrentArgsEND contained             /[^[:space:]}][^;]*/          nextgroup=rtorrentSemicolon skipwhite
syn match rtorrentArgsEND contained transparent /=/       contains=rtorrentEq nextgroup=rtorrentArgsEND skipwhite
syn match rtorrentArgsEND contained transparent /;/       contains=rtorrentSemicolon
syn match rtorrentArgsEND contained             /,.*/
"}}}

function! s:mkArgs(prefix, nest, args) abort                             "{{{
  if empty(a:args)
    return ['rtorrentArgsEND']
  endif
  " restore cached
  let cached = s:state.lookupArgCache(a:prefix, a:args)
  if get(cached, 'found')
    call s:cache.load_cached(cached)
    return [cached.name] + cached.needed
  endif
  " initialize & store new
  let [item, nextargs] = s:argsCreateSyntax(a:prefix, a:nest, cached.name, a:args[0], a:args[1:])
  call s:state.putArgCache(cached.name, item, nextargs)
  return [cached.name] + nextargs
endfunction"}}}

function! s:argsCreateSyntax(prefix, nest, name, opts, next) abort       "{{{
  let s:cache.loaded_groups[a:name] = 1
  let repeat    = get(a:opts, 'repeat', v:false)
  let highlight = get(get(a:opts, 'options', {}), 'highlight', v:none)
  let strLevel  = get(a:nest, 'S', 1)
  let semicolon = strLevel > 1 || (get(a:nest, 'P', 1) <= 1 && get(a:nest, 'D', 1) <= 1 && get(a:nest, 'F', 1) <= 1)
  let nextargs  = (!repeat && !empty(a:next)) ? s:mkArgs(a:prefix, a:nest, a:next) : []
  let nextgroup = (repeat ? [a:name] : nextargs[:1]) + ['rtorrentArgsEND']
  let settings  = #{
          \ options: #{contained: 1, keepend: 1, extend: 0, transparent: empty(highlight), skipwhite: 1, skipnl: 1},
          \ contains: rtorrent#nestedGroups(a:nest, get(a:opts, 'contains', [])),
          \ nextgroup: rtorrent#nestedGroups(a:nest, nextgroup),
          \ patterns: [
          \   #{start: '=', matchgroup: 'rtorrentEq'},
          \   #{start: ',', matchgroup: 'rtorrentComma'},
          \   #{skip: rtorrent#syntax#slashes((1 << strLevel) - 1) .. '\_.'},
          \   #{end: (',', 'me=s-1'), matchgroup: 'rtorrentComma'},
          \   #{end: ('}', 'me=s-1')}] +
          \   (semicolon ? [#{end: (';', 'me=s-1'), matchgroup: 'rtorrentSemicolon'}] : []) +
          \   [#{end: '\%#=1$'}],
          \ highlight: highlight,
          \}

  let syntaxRegion = rtorrent#syntax#region(a:name, settings)
  " In case ; is the first thing that matches, argument list is over and we
  " should avoid trying any nextgrop= matches anymore
  let syntaxMatchEnd = 'syn match ' .. a:name .. ' /;/ contained transparent extend contains=rtorrentSemicolon'
  let setupHL = !empty(highlight) ? ('hi def link '.. a:name .. ' ' .. rtorrent#nested(#{S: a:nest.S}, highlight)) : ''
  let result = join([syntaxRegion, syntaxMatchEnd, setupHL], " | ")
  exe result
  return (result, nextargs)
endfunction "}}}

" MethodKnownName: known method names (keywords) from generated
exe 'syn keyword rtorrentMethodKnownName contained' join(s:state.method_names(), ' ')

" Commands setup:
" Add keyword patterns for all method names we wish to highlight...
" Add region matches method jk
Nested -range=PDCF -each:it=s:state.commands()
      \  let [nextgroup ; _] = s:mkArgs('{prefix}', {nest}, {it.args})
      \ | let common = 'contained skipwhite nextgroup=' .. nextgroup
      \ | exe 'syn' get({it.cmd},'regex') ? 'match' : 'keyword' '{prefix}Command{it.group}Eq' get({it.cmd},'regex') ? ('+\<'..get({it.cmd},'pattern')..'\>+ display') : get({it.cmd},'pattern') common
      \ | exe 'syn' get({it.cmd},'regex') ? 'match' : 'keyword' '{prefix}DollarCommand'       get({it.cmd},'regex') ? ('+\<'..get({it.cmd},'pattern')..'\>+ display') : get({it.cmd},'pattern') common

" Group all subgroups in one list
Nested -range=PDCF -auto-groups syn cluster  rtorrentCommandEqList     add=rtorrent{NEST}Command.*Eq
Nested -range=PDCF -auto-groups syn cluster  rtorrentDollarCommandList add=rtorrent{NEST}DollarCommand.*

" Strings                                                                 {{{1
" EscapeChar: used to build patterns for nested strings.                  {{{
"
" NOTE: Important to define before nested string patterns.

Nested -range=S syn match rtorrent{NEST}EscapeChar contained  +[v|rtorrent#syntax#slashes((1<<{SLEVEL})-1)|]\_.+
"}}}
" String: plain simple string literals.                                   {{{
call s:mkNestedStrings('rtorrentString', '"', { nest, level, config -> config->extend(#{
      \ contains: config.contains + [ '@Spell', 'rtorrentContinue', 'rtorrentString' ],
      \ })})->execute()
"}}}
" StringEval: with quotation marks and statement highlighting.            {{{
"
" Should be surrounded with quotation marks when used as an argument in a
" method call (or the keys with special meaning have to be "\-escaped".
"
" TODO allow extend?

call s:mkNestedStrings('rtorrentStringEval', '"', { nest, level, config -> config->extend(#{
      \ options: config.options->extend(#{transparent: 1}),
      \ contains: config.contains + ['@rtorrentArgumentList', '@rtorrentCommandEqList']
      \  + (level < s:state.nested.S ? ['rtorrentString'] : [])
      \ })})->execute()
"}}}
"}}}1
" Braces & Parentheses                                                    {{{1
" CurlyItem                                                               {{{
"
" [SPDF ] Transparent region that matches each item of the curly list in sequence.

Nested -range=PDCF -auto-groups syn region rtorrent{NEST}CurlyItem contained extend keepend transparent
      \ start=+[^}[:space:]]+rs=s-1
      \ matchgroup=rtorrentComma end=+,+
      \ matchgroup=NONE end=+}+me=s-1 end=+\%#=1$+
      \ contains=@rtorrentObjectList,@rtorrentCommandEqList,rtorrentString
      \ skipwhite nextgroup=rtorrent{NEST}CurlyItem
" }}}
" SC: Curvy braces lists                                                  {{{
call s:mkNestedParens('rtorrentP', 'C', '{', '}', ['rtorrentCurlyItem'])->execute()
"}}}
" SP: Single parentheses                                                  {{{
call s:mkNestedParens('rtorrentP', 'P', '(', ')', ['@rtorrentObjectList', '@rtorrentCommandEqList'])->execute()
"}}}
" DP: Double parentheses                                                  {{{
" Note that "(( ... ), ... )" (or variations) aren't valid constructs, so
" we do not need to care about matching "((" with "))"
call s:mkNestedParens('rtorrentP', 'D', '((', '))', ['@rtorrentObjectList', '@rtorrentCommandEqList'])->execute()
"}}}
" SF: Function wrapping                                                   {{{
" The lookahead is to prevent the region beginning in a "{(...), ...}".
call s:mkNestedParens('rtorrentP', 'F', '\%#=1{(\ze\v%(\_[^()]*\)[^}])@500!', ')}', ['@rtorrentObjectList', '@rtorrentCommandEqList'])->execute()
"}}}
"}}}1
" Command substitution ($cmd=...)                                         {{{1
"
" BeginDollarCommand(S)
" A dollar begins a command eval interpolation. Available for all strings.
"
"    print = "$cmd=arg1,arg2"
"
" Next group starts method name & arguments. XXX: it does?


" (S) DollarCommand XXX what is this

Nested syn region  rtorrent{NEST}BeginDollarCommand contained keepend extend transparent
      \ matchgroup=rtorrentDollar start=+\\\$+ start=+\$+ skip=+\\\_.+
      \ matchgroup=NONE end=+,+me=s-1 end=+}+me=s-1 excludenl end=+$+
      \ contains=@rtorrent{NEST}CommandEqList

Nested syn region  rtorrent{NEST}BeginDollarCommand contained keepend extend transparent
      \ matchgroup=rtorrentDollar start=+"\\\$+ start=+"\$+ end=+"+
      \ contains=@rtorrent{NEST}CommandEqList
"}}}1
" Separators                                                              {{{1
"
" These are used in method call syntax.

syn match   rtorrentEq              display contained "="
syn match   rtorrentComma           display contained ","
syn match   rtorrentSemicolon       display contained +;+
"}}}1
" Line continuation                                                       {{{1
"
" The "*Extend" version will extend the containing region if necessary.

syn match   rtorrentContinue        contained        "\\$\n"
syn match   rtorrentContinueExtend  contained extend "\\$\n"

"}}}1

" :syn sync ... (speed)                                                   {{{1

"syn sync fromstart

syn sync minlines=1 maxlines=50 linebreaks=0

syn sync linecont +\\$+

" sync point at the beginning of lines that begin a statement or are empty
" sync at top-level statements only, for correct nested highlights

"syn sync region rtorrentSyncSkip start=+^\%(\\\n\)\@2<!+ms=e-1 skip=+\\$\n+ excludenl end=+\%#=1$+ nextgroup=rtorrentSyncTOP,rtorrentSyncSkip

syn sync match  rtorrentSyncTOP grouphere rtorrentComment   +^\s*\ze#+
syn sync match  rtorrentSyncTOP grouphere rtorrentStatement +^\%(\\\n\)\@2<!\ze\h+
syn sync match  rtorrentSyncTOP grouphere NONE +[^\\]$+

syn sync region  rtorrentSyncTOP start=+^\s*\h+ skip=+\\$\n+ end=+$+

syn sync match  rtorrentSyncLineClear +^$+    nextgroup=rtorrentSyncTOP,rtorrentSyncLineClear
syn sync match  rtorrentSyncLineClear +\\$\n+ nextgroup=rtorrentSyncTOP,rtorrentSyncLineClea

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
Nested -auto-groups -range=PDCF hi def link  rtorrentBeginDollarCommand rtorrentDollar
Nested -auto-groups -range=PDCF hi def link  rtorrentDollarCommand      rtorrentDollar

" Cmd names (cmd groups)
hi def link rtorrentCommandCore        Operator
hi def link rtorrentCommandArgument    PreProc
hi def link rtorrentCommandDefault     Normal
hi def link rtorrentMethodKnownName    Type
hi def link rtorrentCommand            Identifier

" Arguments
hi def link rtorrentArgsEND ErrorMsg

" Default highlight links for grouped commands
Nested -each:GROUP=s:state.cmd_groups->keys() -range=PDCF
      \ hi def link rtorrent{NEST}Command{GROUP}Eq rtorrentCommand{GROUP}
" Default highlight of the command name in different (defined) cmd groups.
Nested -each:GROUP=s:state.cmd_groups->keys() -range=PDCF
      \ hi def link rtorrentCommand{GROUP} rtorrentCommand

" Nested strings                                                          {{{2
Nested -range=S hi def link rtorrentS{SLEVEL}String     rtorrentString{SLEVEL}
Nested -range=S hi def link rtorrentS{SLEVEL}StringBare rtorrentStringNoQuotes{SLEVEL}
Nested -range=S hi def link rtorrentS{SLEVEL}EscapeChar rtorrentEscapeChar{SLEVEL}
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
let &cpoptions = s:cpo_save
unlet s:cpo_save
