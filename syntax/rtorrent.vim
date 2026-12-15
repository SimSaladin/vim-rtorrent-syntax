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
let g:rtorrent_syntax_nested_strings = get(g:, 'rtorrent_syntax_nested_strings', 3)
let g:rtorrent_syntax_nested_braces  = get(g:, 'rtorrent_syntax_nested_braces',  2) " {...}
let g:rtorrent_syntax_nested_parens  = get(g:, 'rtorrent_syntax_nested_parens',  5) " (...)
let g:rtorrent_syntax_nested_dparens = get(g:, 'rtorrent_syntax_nested_dparens', 4) " ((...))
let g:rtorrent_syntax_nested_flist   = get(g:, 'rtorrent_syntax_nested_flist',   5) " {(...)}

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

" Helpers                                                                 {{{1
" Parens & Strings nesting                                                {{{2
function! s:mkNestedParens(type, args = {}) abort                        "{{{
  " @param args.start      pattern
  " @param args.end        pattern
  " @param args.limit      number (1)
  " @param args.contains   string | list[string] | (lvl:number -> (list[string] | string))
  " @param args.matchgroup string | (lvl:number -> string)
  " @param args.options    string | list[string]
  " @param args.namebase   string ('')
  let namebase = 'rtorrent' .. s:GetAs(a:args, 'namebase', '') .. a:type
  let limit    = s:GetAs(a:args, 'limit', 1)
  for lvl in range(1, limit)
    let name       = namebase .. (lvl == 1 ? '' : lvl)
    let matchgroup = s:GetAs(a:args, 'matchgroup', 'rtorrent' .. a:type .. 'Delimiter' .. lvl, v:t_string, lvl)
    let contains   = s:GetAs(a:args, 'contains', [], v:t_list, lvl, limit > 1 ? {x -> [x, namebase .. (lvl < limit ? lvl + 1 : '')]} : v:none)
    let options    = s:GetAs(a:args, 'options', [], v:t_list) + ['contained', 'keepend', 'extend', 'fold']
    execute 'syn region' name join(options, ' ')
          \ 'contains='   .. join(contains, ',')
          \ 'matchgroup=' .. matchgroup
          \ 'start="'     .. s:GetAs(a:args, 'start', '(') .. '"'
          \ 'end="'       .. s:GetAs(a:args, 'end', ')') .. '"'
          \ 'end="\\\@1<!\_$"'
  endfor
endfunction"}}}

function! s:mkNestedStrings(base, args = {}) abort                       "{{{
  " @param args.limit      number (1)
  " @param args.matchgroup string | (level:number -> string)
  " @param args.contains   list[string] | (level:number -> list[string])
  " @param args.options
  let limit = s:GetAs(a:args, 'limit', 1)
  for lvl in range(1, limit)
    let group      = a:base .. lvl
    let matchgroup = s:GetAs(a:args, 'matchgroup', a:base .. 'Delimiter' .. lvl, v:t_string, lvl)
    let contains   = s:GetAs(a:args, 'contains', [], v:t_list, lvl, lvl < limit ? {x -> [x, a:base..(lvl+1)]} : v:none)
    call s:mkStringRegion(group, lvl, matchgroup, contains, s:GetAs(a:args, 'options', []))
    if matchgroup !=# group
      execute 'hi def link' matchgroup lvl == 1 ? 'StringDelimiter' : group
    endif
  endfor
endfunction"}}}

function! s:mkStringRegion(name, lvl, mgroup, contains, opts) abort      "{{{
  let xs  = [a:name]
  let xs += ['contained', 'keepend', 'extend'] + a:opts
  let xs += ['contains='   .. join(a:contains, ',')]
  let xs += ['matchgroup=' .. a:mgroup]
  let xs += ['start=+'     .. s:GetStringDelimPat('"', a:lvl) .. '+']
  let xs += ['end=+'       .. s:GetStringDelimPat('"', a:lvl, a:lvl + 1) .. '+']
  " Alternative end patterns: EOF without line-continuation,
  " outer string(s) end (no closing delimiter)
  let xs += ['matchgroup=NONE']
  let xs += ['end=+\\\@1<!\_$+']
  let xs += map(range(2, a:lvl), {_,l ->
        \ 'end=+' .. s:GetStringDelimPat('"', l - 1) .. '+me=s-1'})
  execute 'syn region' join(xs, ' ')
endfunction"}}}

function! s:GetStringDelimPat(char, depth, depth2 = a:depth) abort       "{{{
  let d = a:char
  for _ in range(1, a:depth)
    let d = escape(d, '\' .. a:char)
  endfor
  let s = '\'
  for _ in range(1, a:depth2)
    let s = escape(s, '\')
  endfor
  return '\%(\_^\|\%([^\\]\%(' .. s .. '\)*\)\@<=\)' .. d
endfunction"}}}

function! s:defaultNestedHL(prefix, start, end) abort                    "{{{
  " Rotate nested delimiter colors
  for i in range(a:start, max([a:start - 1, a:end]))
    exe 'hi def link' a:prefix .. i a:prefix .. i % a:start + 1
  endfor
endfunction "}}}

" Command specifics                                                       {{{2
function! s:mkCommands(cmds) abort                                       "{{{
  for [k, x] in items(a:cmds)
    call s:mkCommandArgs(k, type(x) == v:t_list ? #{args: x} : x)
  endfor
endfunction "}}}

function! s:mkCommandArgs(id, opts) abort                                "{{{
  " @param id         string
  "     Name of the command. Matched literally, unless opts.regex is set.
  " @param opts.args  list[ArgumentSpec]  ([])
  "     List of arguments the command expects and their syntax & highlight
  "     configurations.
  " @param opts.regex bool                (v:false)
  "     if true, 'id' is expected to be a pattern that is matched exactly
  " @param opts.nameGroup string
  "     Command group name (command name prefix). Used to setup command name
  "     highlighting.
  let slug = substitute(a:id, '\W\+', '_', 'g')
  let regex = get(a:opts, 'regex', v:false)
  let cmdPattern = regex ? a:id : escape(a:id, '.')
  let args = get(a:opts, 'args', [])

  " Add syntax item for the command name
  let nameGroup = get(a:opts, 'nameGroup', !regex ? substitute(a:id, '^\(\w\+\).*', '\1', '') : '')
  if !empty(nameGroup)
    if !regex
      exe 'syn keyword rtorrentCmds_' .. nameGroup 'contained containedin=rtorrentCmdName' a:id
    else
      exe 'syn match   rtorrentCmds_' .. nameGroup 'contained containedin=rtorrentCmdName' '"\<' .. a:id .. '\>"'
    endif
  endif

  " top-level, "cmd = ..."
  execute 'syn match rtorrentLhs     contained transparent contains=rtorrentContinue,rtorrentCmdName,rtorrentEq'
        \ '/' .. cmdPattern .. '\s*=\%(\s*\\\n\)*/' 'nextgroup=rtorrentCmd_' .. slug 'skipwhite' 'containedin=rtorrentStatement'
  " in expression, "cmd, ..."
  execute 'syn match rtorrentCommand contained transparent contains=rtorrentContinue,rtorrentCmdName,rtorrentDelimiter'
        \ '/' .. cmdPattern .. '\s*,\%(\s*\\\n\)*/' 'nextgroup=rtorrentCmd_' .. slug 'skipwhite' 'containedin=@rtorrentParensANY'
  call s:mkArgs('rtorrentCmd_' .. slug, args, 1)

  " inside string literal, "cmd = ..."
  for x in [1, 2, 3]
    let ng = 'rtorrentCmdS' .. x .. '_' .. slug
    execute 'syn match rtorrentStringCommand' .. x 'contained transparent contains=rtorrentEq,rtorrentContinue,rtorrentCmdName'
          \ '/' .. cmdPattern .. '\s*=\%(\s*\\\n\)*/' 'nextgroup=' .. ng 'skipwhite'
    call s:mkArgs(ng, args, x + 1)
  endfor
endfunction"}}}

function! s:mkArgs(group, args, nestedSL) abort                          "{{{
  for [i, x] in items(a:args)
    let opts             = x->copy()
    let opts['_argsLen'] = a:args->len()
    let opts['contains'] = map(get(opts, 'contains', [])->copy(), {_, v ->
          \ substitute(v, '\(StringEval\|StringCommand\)$', '\1' .. a:nestedSL, 'g')})
    call s:mkArg(a:group, i + 1, opts)
  endfor
endfunction "}}}

function! s:mkArg(name, pos, opts={}) abort                              "{{{
  " @param opts.repeat
  " @param opts.contains
  " @param opts.nextgroup
  " @param opts.options    list[string] ([])
  let name      = s:ArgSynGroup(a:pos, a:name, a:opts)
  let repeat    = get(a:opts, 'repeat', v:false)
  let contains  = ['@rtorrentParens'] + get(a:opts, 'contains', [])
  let options   = ['contained', 'skipwhite', 'keepend', 'transparent'] + get(a:opts, 'options', [])
  let nextgroup = repeat ? [name] : get(a:opts, 'nextgroup', s:ArgSynGroup(a:pos + 1, a:name, a:opts, 1))
  execute 'syn region' name join(options, ' ') 'start=/\S/me=s-1'
        \ 'matchgroup=rtorrentDelimiter end=",\%(\s*\\\n\)*"'
        \ !empty(contains)  ? 'contains='  .. join(contains, ',') : ''
        \ !empty(nextgroup) ? 'nextgroup=' .. join(nextgroup, ',') : ''
endfunction"}}}

function! s:ArgSynGroup(pos, name, opts, rlist = 0) abort                "{{{
  if a:rlist
    return a:pos <= 1 ? [a:name] : a:pos <= get(a:opts, '_argsLen', 20) ? [a:name .. '__' .. a:pos] : []
  else
    return a:pos <= 1 ?  a:name  : a:pos <= get(a:opts, '_argsLen', 20) ? (a:name .. '__' .. a:pos) : v:none
  endif
endfunction "}}}

" Generic utils                                                           {{{2
function! s:GetWith(obj, k, def, args, f={x -> x}) abort                 "{{{
  let V = get(a:obj, a:k, a:def)
  return type(V) == v:t_func ? call(V, a:args) : a:f(V)
endfunction "}}}

function! s:GetAs(obj, k, def=v:none, t=v:none, args=[], f=v:none) abort "{{{
  let args = type(a:args) == v:t_list ? a:args : [a:args]
  if a:t == v:t_list
    return flatten(s:GetWith(a:obj, a:k, a:def, args, a:f != v:none ? a:f : {x -> [x]}), 1)
  else
    return s:GetWith(a:obj, a:k, a:def, args)
  endif
endfunction "}}}

" Comments                                                                {{{1
" Comment:                                                                {{{2
syn region rtorrentComment start=+\_^\s*#+me=e-1 skip=+\n\s*#+ end=+\_$+ keepend fold
      \ contains=@Spell,rtorrentTodo
" Todo:                                                                   {{{2
syn keyword rtorrentTodo FIXME NOTE TODO XXX contained

" Primitives                                                              {{{1
" CLUSTER Literal: Any literal except type or string                      {{{2
syn cluster rtorrentLiteral contains=rtorrentBool,rtorrentNumber,rtorrentSize,rtorrentCtrlChar,rtorrentOctalKey,rtorrentTime,rtorrentInterval

" Number: Number without unit suffix: "123", "-300", "1.2346".            {{{2
syn match   rtorrentNumber   "-\?\<\d\+\%([.]\d\+\)\?\>"  contained

" Size: Size or rate with a unit suffix. "120K", "12534M".                {{{2
syn match   rtorrentSize     "\c\<\d\+[KMG]\?\>"          contained contains=rtorrentUnit
syn match   rtorrentUnit     "\a\+"                       contained

" StringKey: See: CAKey                                                   {{{2
" TODO: missing: ["(),\{}]
syn match   rtorrentStringKey +[|!*+~\x23-\x27\x2D-x5B\x5D-\x7A]+ contained
syn region  rtorrentStringKey matchgroup=rtorrentString2 start=+"+ skip=+\\"+ end=+"+ contained oneline

" CtrlChar: Control character (e.g. Ctrl+KEY): "^Q", "^A".                {{{2
syn match   rtorrentCtrlChar "\^[\x01-\x1F\x21-\x7E]\>"   contained

" OctalKey: 4-digit octal used to refer to special keys                   {{{2
" E.g. "5424"
syn match   rtorrentOctalKey "\<\o\{4}\>"                 contained

" Bool: Values interpreted as booleans                                    {{{2
syn keyword rtorrentBool true false yes no on off enable disable contained

" EscapeChar: escaped character inside string literal                     {{{2
syn match rtorrentEscapeChar "\\." contained

" Interval: time interval e.g. "[dd:]hh:mm[:ss]".                         {{{2
syn match rtorrentInterval    +\<\d\+\%(:\d\+\)\{1,2}\>+ contained contains=rtorrentTimeHours transparent
syn match rtorrentInterval    +\<\d\+\%(:\d\+\)\{3}\>+   contained contains=rtorrentTimeDays  transparent

" Time: time specification e.g. "hh:mm[:ss]".                             {{{2
" ...as recognized by (at least) "schedule="
syn match rtorrentTime        +\<\d\+\%(:\d\+\)\{1,2}\>+ contained contains=rtorrentTimeHours transparent
syn match rtorrentTimeDays    +\d\+:+ contained nextgroup=rtorrentTimeHours   contains=rtorrentTypeDelimiter
syn match rtorrentTimeHours   +\d\+:+ contained nextgroup=rtorrentTimeMinutes contains=rtorrentTypeDelimiter
syn match rtorrentTimeMinutes +\d\++  contained
syn match rtorrentTimeMinutes +\d\+:+ contained nextgroup=rtorrentTimeSeconds contains=rtorrentTypeDelimiter
syn match rtorrentTimeSeconds +\d\++  contained

" Type: Types used in e.g. method.insert=                                 {{{2
" "simple", "string", "static", etc.
syn keyword rtorrentType simple string const private value multi rlookup static contained
      \ nextgroup=rtorrentTypeDelimiter skipwhite

" Strings                                                                 {{{1
" StringEvalN: (see below)                                                {{{2
for x in [1, 2, 3]
  exe 'syn match rtorrentStringEval' .. x '/\W\@1<=\s*\zs[^[:cntrl:]{(\[,"\])}]\+/ contained keepend transparent'
        \ 'contains=rtorrentContinue,rtorrentDelimiter,@rtorrentLiteral,rtorrentStringCommand' .. x
endfor

" StringN: Strings (nested) that do not contain commands                  {{{2
call s:mkNestedStrings('rtorrentString', #{
      \ limit: g:rtorrent_syntax_nested_strings,
      \ contains: ['@Spell', 'rtorrentContinue', 'rtorrentEscapeChar'],
      \})

" StringEvalN: Strings (nested) that contain statements                   {{{2
call s:mkNestedStrings('rtorrentStringEval', #{
      \ limit: g:rtorrent_syntax_nested_strings,
      \ matchgroup: {l -> 'rtorrentStringDelimiter' .. l},
      \ contains: {l -> ['rtorrentEscapeChar', '@rtorrentStringList' .. l]},
      \ options: ['transparent'],
      \})

" Statements (TOP)                                                        {{{1
" Statement TOP: Transparent syntax item for one top-level statement      {{{2
" E.g.  "foo = bar\..."
syn region rtorrentStatement start=+\_^[a-zA-Z_]+ skip=+\\\n+ end=+\_$+ contains=rtorrentLhs,@NoSpell keepend transparent fold

" Lhs: e.g. method identifier and the "="; "foobar =".                    {{{2
syn match  rtorrentLhs +\_^\k\+\s*=\%(\s*\\\n\)*+ contained transparent contains=rtorrentCommand nextgroup=rtorrentRhs skipwhite

" Rhs: Accurate hilighting here depends on which command is on the LHS.   {{{2
syn region rtorrentRhs start=+.+me=s skip=+\\\n+ end=+\_$+ contained keepend transparent contains=@rtorrentRhsTOP

" RhsTOP: Common groups in Statements' RHS (e.g. arguments)               {{{2
" Usual syntax items on right-hand-side of a stmt/method call (either "m = ..." or "(m, ...)" form)
syn cluster rtorrentRhsTOP contains=rtorrentContinue,rtorrentDelimiter,@rtorrentLiteral,rtorrentCommand,@rtorrentParens,rtorrentString1

" StringListN: Common groups in string literals that contain commands.    {{{2
for x in [1, 2, 3]
  let gn = 'rtorrentStringList' .. x
  exe 'syn cluster' gn 'contains=rtorrentContinue,rtorrentDelimiter,rtorrentDollar,@rtorrentLiteral'
  exe 'syn cluster' gn 'add=rtorrentStringCommand' .. x .. (x < 3 ? (',rtorrentString' .. (x + 1)) : '')
  " TODO needs string nested variants?
  exe 'syn cluster' gn 'add=@rtorrentStringParens'
  " TODO get rid of this here
  exe 'syn cluster' gn 'add=rtorrentCommand'
endfor

" Braces & Parentheses                                                    {{{1
" PC: Curly braces i.e. command lists. "{ ... }".                         {{{2
call s:mkNestedParens('PC', #{start:'{', end:'}', limit:g:rtorrent_syntax_nested_braces, contains:['@rtorrentRhsTOP']})
call s:mkNestedParens('PC', #{start:'{', end:'}', limit:g:rtorrent_syntax_nested_braces, contains:['@rtorrentStringList1'], namebase:'S'})

" PS: single parentheses; command eval "( <cmd>[, <arg>...] )".           {{{2
call s:mkNestedParens('PS', #{start:'(', end:')', limit:g:rtorrent_syntax_nested_parens, contains:['@rtorrentRhsTOP']})
call s:mkNestedParens('PS', #{start:'(', end:')', limit:g:rtorrent_syntax_nested_parens, contains:['@rtorrentStringList1'], namebase:'S'})

" PF: Wrapped function lists; multi-layered "{( ... )}".                  {{{2
" The lookahead in start= is to avoid matching (some instances of) "{(...), ...}"
" ie. parentheses '()' nested inside braces '{}'
call s:mkNestedParens('PF', #{start:'{(\%(\%([^{()}]*\)\{-})[^}]\)\@!', end:')}', limit:g:rtorrent_syntax_nested_flist, contains:['@rtorrentRhsTOP']})
call s:mkNestedParens('PF', #{start:'{(\%(\%([^{()}]*\)\{-})[^}]\)\@!', end:')}', limit:g:rtorrent_syntax_nested_flist, contains:['@rtorrentStringList1'], namebase:'S'})

" PD: Double parens; deferred command: "((<command>[, <args>...]))".      {{{2
call s:mkNestedParens('PD', #{start:'((', end:'))', limit:g:rtorrent_syntax_nested_dparens, contains:['@rtorrentRhsTOP']})
call s:mkNestedParens('PD', #{start:'((', end:'))', limit:g:rtorrent_syntax_nested_dparens, contains:['@rtorrentStringList1'], namebase:'S'})

" CLUSTER Parens: Braces/Parens ALL 1st level NOT in strings.             {{{2
syn cluster rtorrentParens       contains=rtorrentP[SCDF]
" CLUSTER StringParens: Braces/Parens ALL 1st level in strings.           {{{2
syn cluster rtorrentStringParens contains=rtorrentSP[SCDF]
" CLUSTER BracesANY: ALL levels; any context                              {{{2
syn cluster rtorrentBracesANY    contains=rtorrentS\?PC\d*
" CLUSTER ParensANY: ALL levels; any context                              {{{2
syn cluster rtorrentParensANY    contains=rtorrentS\?P[SDF]\d*

" Operators & Delimiters                                                  {{{1
" These should be defined fairly late for sufficient priority
" Continue Eq Dollar Delimiter:                                           {{{2
syn match rtorrentEq             "="     contained
syn match rtorrentDollar         "\$"    contained
syn match rtorrentContinue       "\\\n"  contained
syn match rtorrentDelimiter      "[,;]"  contained
" TypeDelimiter:                                                          {{{2
syn match rtorrentTypeDelimiter  "[-:|]" contained

" Commands                                                                {{{1
" Basics & generic highlight                                              {{{2
" Command: todo refactor?                                                 {{{3
" XXX: can this be removed?
" (command, ...
" (command)
" (command ; ...   " XXX valid?
syn match rtorrentCommand contained "\%((\s*\)\@24<=\k\+\s*\%(\_$\|,\|\ze[);]\)" transparent
      \ contains=rtorrentDelimiter
      \ containedin=@rtorrentParensANY
" XXX: the " is probably never matched?
" [;",({] command = ...
syn match rtorrentCommand contained /\%(\_^\|\%([{(";,]\%(\\\n\|\s\)*\)\@24<=\|\$\)\k\+\s*=/ transparent
      \ contains=rtorrentEq,rtorrentDollar

" StringCommandN: Command invocations inside (nested) string literals     {{{3
for x in [1, 2, 3]
  " ( command, ... | ( command )
  exe 'syn match rtorrentStringCommand' .. x '/\%((\%(\\\n\|\s\)*\)\@<=\k\+\s*\%(\ze[,)]\|\_$\)/' 'contained transparent contains=rtorrentCmdName,rtorrentEq,rtorrentDelimiter'
  " x command= ...
  exe 'syn match rtorrentStringCommand' .. x '/\%([";,{=]\%(\\\n\|\s\)*\)\@<=\k\+\s*\%(=\|\_$\)/' 'contained transparent contains=rtorrentCmdName,rtorrentEq,rtorrentDelimiter'
  " ^ command= ...
  exe 'syn match rtorrentStringCommand' .. x '/\%(\_^\%(\\\n\|\s\)*\)\@<=\k\+\s*\%(=\|\_$\)/'     'contained transparent contains=rtorrentCmdName,rtorrentEq,rtorrentDelimiter'
  "   $command= ...
  exe 'syn match rtorrentStringCommand' .. x '/\$\k\+\s*\%(=\|\_$\)/'                             'contained transparent contains=rtorrentCmdName,rtorrentEq,rtorrentDollar'
endfor

" CmdName: Known command names                                            {{{3
syn match rtorrentCmdName /\k\+/   contained containedin=rtorrentCommand
syn match rtorrentCmdName /"\k\+"/ contained containedin=rtorrentCommand

" CAString: String argument.                                              {{{3
" May or may not have begin/end delimiters ('"..."').
syn cluster rtorrentCAString contains=rtorrentString1,rtorrentBareString
" CAString: String argument that is a keyboard key reference              {{{3
" E.g. "&", "^G", "0123", "...", etc.
syn cluster rtorrentCAKey    contains=rtorrentCtrlChar,rtorrentOctalKey,rtorrentStringKey
" BareString: Strings that are not surrounded by quote delimiters.        {{{3
" Treated as a string implicitly.
syn match rtorrentBareString contained /\W\@1<=\s*\zs[^[:cntrl:]{(\[,"\])}]\+/ contains=rtorrentEscapeChar

" Specifications                                                          {{{2
" Builtins                                                                {{{3

" "if = <cond>, <then>, <elif_else>"
" "schedule = <name>, <time>, <time>, <command>"

call s:mkCommands({
      \ 'do': #{args: [
      \   #{contains: ['rtorrentStringEval'], repeat: v:true},
      \ ]},
      \ 'branch': [
      \   #{contains: ['rtorrentStringEval', 'rtorrentStringCommand', '@rtorrentLiteral']},
      \   #{contains: ['rtorrentStringEval', 'rtorrentStringCommand', '@rtorrentLiteral']},
      \   #{contains: ['rtorrentStringEval', 'rtorrentStringCommand', '@rtorrentLiteral']},
      \ ],
      \ })

syn keyword rtorrentCmds_builtin contained containedin=rtorrentCmdName
      \ do print cat value
      \ try
      \ catch
      \ convert.date
      \ convert.elapsed_time
      \ convert.time
      \ convert.time_delta
      \ file.append
      \ group.insert
      \ import
      \ import.return
      \ try_import
      \ schedule
      \ schedule.remove

syn keyword rtorrentCmds_conditional contained containedin=rtorrentCmdName
      \ if branch and or not less greater equal compare
      \ false
      \ match
      \ elapsed.less
      \ elapsed.greater

" argument.*                                                              {{{3
syn keyword rtorrentCmds_argument contained containedin=rtorrentCommand,rtorrentStringCommand1
      \ argument.0 argument.1 argument.2 argument.3

" d.*                                                                     {{{3

call s:mkCommands({
      \ 'd.multicall2': [
      \   #{contains: ['@rtorrentCAString']},
      \   #{contains: ['rtorrentStringEval'], repeat: v:true},
      \ ],
      \ })

syn keyword rtorrentCmds_d contained containedin=rtorrentCmdName
      \ d.custom
      \ d.custom.if_z
      \ d.custom.items
      \ d.custom.keys
      \ d.custom.set
      \ d.custom_throw
      \ d.multicall.filtered

" execute.*                                                               {{{3
syn keyword rtorrentCmds_execute contained containedin=rtorrentCmdName
      \ execute
      \ execute.throw
      \ execute.throw.bg
      \ execute.nothrow
      \ execute.nothrow.bg
      \ execute.raw
      \ execute.raw.bg
      \ execute.raw_nothrow
      \ execute.raw_nothrow.bg
      \ execute.capture
      \ execute.capture_nothrow
      \ execute.system
      \ execute.system.bg
      \ execute.system_nothrow
      \ execute.system_nothrow.bg
      \ execute.system_capture
      \ execute.system_capture_nothrow

" lua.execute.*                                                           {{{4
syn keyword rtorrentCmds_execute contained containedin=rtorrentCmdName
      \ lua.execute
      \ lua.execute.str

" f.*                                                                     {{{3
syn keyword rtorrentCmds_f contained containedin=rtorrentCmdName
      \ f.multicall

" p.*                                                                     {{{3
syn keyword rtorrentCmds_p contained containedin=rtorrentCmdName
      \ p.multicall
      \ p.call_target

" log.*                                                                   {{{3
syn keyword rtorrentCmds_log contained containedin=rtorrentCmdName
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

" math.*                                                                  {{{3
syn keyword rtorrentCmds_math contained containedin=rtorrentCmdName
      \ math.add
      \ math.sub
      \ math.mul
      \ math.div
      \ math.mod
      \ math.min
      \ math.max
      \ math.cnt
      \ math.avg
      \ math.med

" method.*                                                                {{{3

call s:mkCommands({
      \ 'method.insert': [
      \   #{contains: ['rtorrentCmdName']},
      \   #{contains: ['rtorrentType', 'rtorrentTypeDelimiter']},
      \   #{contains: ['rtorrentStringEval', 'rtorrentCommand']},
      \   ],
      \ 'method.insert.value': [
      \   #{contains: ['rtorrentCmdName']},
      \   #{contains: ['rtorrentNumber']},
      \ ],
      \ 'method.insert.bool': [
      \   #{contains: ['rtorrentCmdName']},
      \   #{contains: ['rtorrentBool']},
      \ ],
      \ 'method.insert.string': [
      \   #{contains: ['rtorrentCmdName']},
      \   #{contains: ['@rtorrentCAString']},
      \ ],
      \ 'method\.insert\.\%(\%(s_\)\?c_\)\?simple': #{
      \   args: [
      \     #{contains: ['rtorrentCmdName']},
      \     #{contains: ['@rtorrentCAString']},
      \   ],
      \   nameGroup: 'method',
      \   regex: v:true,
      \ },
      \ 'method.set_key': [
      \   #{contains: ['@rtorrentCAString']},
      \   #{contains: ['@rtorrentCAString']},
      \   #{contains: ['rtorrentStringEval']},
      \ ],
      \ })

syn keyword rtorrentCmds_method contained containedin=rtorrentCmdName
      \ method.insert.list
      \ method.erase
      \ method.redirect
      \ method.get
      \ method.set
      \ method.has_key
      \ method.list_keys

" session.*                                                               {{{3
syn keyword rtorrentCmds_session contained containedin=rtorrentCmdName
      \ session.name
      \ session.on_completion
      \ session.path
      \ session.path.set
      \ session.save
      \ session.use_lock

" string.*                                                                {{{3
syn keyword rtorrentCmds_string contained containedin=rtorrentCmdName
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
syn keyword rtorrentCmds_system contained containedin=rtorrentCmdName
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

" t.*                                                                     {{{3
syn keyword rtorrentCmds_t contained containedin=rtorrentCmdName
      \ t.multicall

" view.*                                                                  {{{3

" "view.filter_on = STRING[, STRING[, ...]"
call s:mkCommands({
      \ 'view.filter': [
      \   #{contains: ['@rtorrentCAString']},
      \   #{contains: ['rtorrentStringEval']},
      \ ],
      \})

syn keyword rtorrentCmds_view contained containedin=rtorrentCmdName
      \ view.add
      \ view.filter_on
      \ view.sort
      \ view.sort_current
      \ view.sort_new

" pyro.* (rtorrent-ps/pyroscpe only)                                      {{{3

call s:mkCommands({
      \ 'pyro.bind_key': [
      \   #{contains: ['@rtorrentCAString']},
      \   #{contains: ['@rtorrentCAKey']},
      \   #{contains: ['rtorrentStringEval']},
      \ ],
      \ })

" From user configuration (optional)                                      {{{2
if exists('g:rtorrent_syntax_commands')
  call s:mkCommands(g:rtorrent_syntax_commands)
endif

" Misc. syntax settings                                                   {{{1
" :syn iskeyword                                                          {{{2
" Include "." in keywords
syn iskeyword @,48-57,192-255,_,.

" :syntax sync                                                            {{{2
" sync point at the beginning of comment lines
syntax sync match  rtorrentSync groupthere rtorrentComment "\_^\s*#"

" sync point at the beginning of lines that begin a statement or are empty
syntax sync match  rtorrentSync grouphere  rtorrentStatement "\%(\\\n\)\@2<!\_^\ze\k"
syntax sync match  rtorrentSync grouphere  NONE "\_^\_$"

" skip over top-level statements when looking for sync points
syntax sync region rtorrentSync start=+\_^\S+ skip=+\\\n+ end=+\_$+

syntax sync linecont "\\\_$"

" :highlight def ...                                                      {{{1
" Comments TODOs:                                                         {{{2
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
hi def      rtorrentString3  ctermfg=5   guifg=#d33682 gui=underline cterm=underline

call s:defaultNestedHL('rtorrentString', 4, g:rtorrent_syntax_nested_strings)

hi def link rtorrentStringKey  Character
hi def link rtorrentBareString rtorrentString1

" PC Curly Braces:                                                        {{{2
hi def rtorrentPCDelimiter1  ctermfg=135 guifg=#71A100 gui=bold cterm=bold
hi def rtorrentPCDelimiter2  ctermfg=133 guifg=#437E00 gui=bold cterm=bold

call s:defaultNestedHL('rtorrentPCDelimiter', 3, g:rtorrent_syntax_nested_braces)

" PS Single Parentheses:                                                  {{{2
hi def rtorrentPSDelimiter1  ctermfg=105 guifg=#0095CA gui=bold cterm=bold
hi def rtorrentPSDelimiter2  ctermfg=103 guifg=#2aa198 gui=bold cterm=bold
hi def rtorrentPSDelimiter3  ctermfg=167 guifg=#9600D6 gui=bold cterm=bold
hi def rtorrentPSDelimiter4  ctermfg=165 guifg=#4544C9 gui=bold cterm=bold
hi def rtorrentPSDelimiter5  ctermfg=165 guifg=#0800D6 gui=bold cterm=bold

call s:defaultNestedHL('rtorrentPSDelimiter', 6, g:rtorrent_syntax_nested_parens)

" DP Double Parentheses:                                                  {{{2
hi def rtorrentPDDelimiter1  ctermfg=167 guifg=#E61052
hi def rtorrentPDDelimiter2  ctermfg=165 guifg=#C82410 gui=bold cterm=bold
hi def rtorrentPDDelimiter3  ctermfg=160 guifg=#C21039
hi def rtorrentPDDelimiter4  ctermfg=162 guifg=#82357E gui=bold cterm=bold

call s:defaultNestedHL('rtorrentPDDelimiter', 5, g:rtorrent_syntax_nested_dparens)

" PF Function Lists:                                                      {{{2
hi def rtorrentPFDelimiter1  ctermfg=5   guifg=#B87E00 gui=bold cterm=bold
hi def rtorrentPFDelimiter2  ctermfg=4   guifg=#B86B00 gui=bold cterm=bold
hi def rtorrentPFDelimiter3  ctermfg=6   guifg=#B85700 gui=bold cterm=bold
hi def rtorrentPFDelimiter4  ctermfg=5   guifg=#B84200 gui=bold cterm=bold
hi def rtorrentPFDelimiter5  ctermfg=4   guifg=#B82C00 gui=bold cterm=bold

call s:defaultNestedHL('rtorrentPFDelimiter', 6, g:rtorrent_syntax_nested_flist)

" Delimiters:                                                             {{{2
hi def link rtorrentDelimiter        Delimiter
hi def link rtorrentTypeDelimiter    Operator
hi def link rtorrentContinue         rtorrentDelimiter
hi def link rtorrentEq               Operator
hi def link rtorrentDollar           PreProc
hi def link rtorrentEscapeChar       SpecialChar

" Commands:                                                               {{{2
hi def link rtorrentCmdName            Identifier
hi def link rtorrentCmds_builtin       Keyword
hi def link rtorrentCmds_argument      PreProc
hi def link rtorrentCmds_conditional   Conditional
hi def link rtorrentCmds_execute       rtorrentCmds_builtin
hi def link rtorrentCmds_string        rtorrentCmds_builtin
hi def link rtorrentCmds_system        rtorrentCmds_builtin
hi def link rtorrentCmds_method        rtorrentCmds_builtin
hi def link rtorrentCmds_log           rtorrentCmds_builtin
hi def link rtorrentCmds_session       rtorrentCmds_builtin
hi def link rtorrentCmds_math          rtorrentCmds_builtin
hi def link rtorrentCmds_d             rtorrentCmds_builtin
hi def link rtorrentCmds_f             rtorrentCmds_builtin
hi def link rtorrentCmds_p             rtorrentCmds_builtin
hi def link rtorrentCmds_t             rtorrentCmds_builtin
hi def link rtorrentCmds_view          rtorrentCmds_builtin
hi def link rtorrentCmds_pyro          rtorrentCmds_builtin

" OUTRO                                                                   {{{1
let b:current_syntax = 'rtorrent'
let &cpoptions = s:cpo_save
unlet s:cpo_save
