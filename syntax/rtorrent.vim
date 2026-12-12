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
" }}}
" ==============================================================================
scriptencoding utf-8

" INTRO                                                                   {{{1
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
"let g:rtorrent_syntax_commands = {}

" Helpers                                                                "{{{1

function! s:mkNestedParens(namebase, type, start, end, args = {}) abort                         "{{{
  " param @args.limit      number (1)
  " param @args.contains   string | list[string] | (depth:number -> (list[string] | string))
  " param @args.matchgroup string | (depth:number -> string)
  " param @args.options    string | list[string]
  let limit = s:GetAs(a:args, 'limit', 1)
  for depth in range(1, limit)
    let name = a:namebase .. a:type .. (depth > 1 ? depth : '')
    let matchgroup = s:GetAs(a:args, 'matchgroup', 'rtorrent' .. a:type .. 'Delim' .. depth, v:t_string, depth)
    let contains = s:GetAs(a:args, 'contains', [], v:t_list, depth,
          \ limit > 1 ? {x -> [x, a:namebase .. a:type .. (depth < limit ? depth + 1 : '')]} : v:none)
    let options = s:GetAs(a:args, 'options', [], v:t_list)
    execute 'syn region' name 'contained keepend extend fold'
          \ join(options, ',')
          \ 'matchgroup=' .. matchgroup
          \ 'start="' .. a:start .. '"'
          \ 'end="' .. a:end .. '"'
          \ 'end="\\\@1<!\_$"'
          \ 'contains=' .. join(contains, ',')
  endfor
endfunction"}}}

function! s:mkNestedStrings(base, args = {}) abort                                              "{{{
  " @param args.limit      number (1)
  " @param args.matchgroup string | (level:number -> string)
  " @param args.contains   list[string] | (level:number -> list[string])
  " @param args.options
  let limit = s:GetAs(a:args, 'limit', 1)
  for lvl in range(1, limit)
    let group = a:base .. lvl
    let matchgroup = s:GetAs(a:args, 'matchgroup', a:base .. 'Delim' .. lvl, v:t_string, lvl)
    let contains   = s:GetAs(a:args, 'contains', [], v:t_list, lvl, lvl < limit ? {x -> [x, a:base..(lvl+1)]} : v:none)
    call s:mkStringRegion(group, lvl, matchgroup, contains, s:GetAs(a:args, 'options', []))
    if matchgroup !=# group
      execute 'hi def link' matchgroup group
    endif
  endfor
endfunction"}}}
function! s:mkStringRegion(name, depth, matchgroup = 'NONE', contains = [], options = []) abort "{{{
  let pat = s:GetStringDelimPat('"', a:depth)
  execute 'syn region' a:name 'contained keepend extend' join(a:options, ' ')
        \ 'matchgroup=' .. a:matchgroup
        \ 'start=+' .. pat .. '+'
        \ 'end=+' .. pat .. '+'
        \ 'end=+\\\@1<!\_$+'
        \ 'contains=' .. join(a:contains, ',')
endfunction"}}}
function! s:GetStringDelimPat(char, depth) abort                                                "{{{
  let d = a:char
  let s = '\'
  for _ in range(1, a:depth)
    let d = escape(d, '\' .. a:char)
    let s = escape(s, '\')
  endfor
  return '\%(\_^\|\%([^\\]\%(' .. s .. '\)*\)\@<=\)' .. d
endfunction"}}}

function! s:mkCommands(cmds) abort                                                              "{{{
  for [cmd, x] in items(a:cmds)
    let args = type(x) == v:t_list ? x : get(x, 'args', [])
    call s:mkCommandArgs(cmd, args)
  endfor
endfunction "}}}
function! s:mkCommandArgs(cmd, args = []) abort                                                 "{{{
  let group = 'rtorrentCmd_' .. substitute(a:cmd, '\W\+', '_', 'g')
  let pat = escape(a:cmd, '.')

  " top-level
  execute 'syn match rtorrentLhs contained transparent'
        \ '/' .. pat .. '\s*=\%(\s*\\\n\)*' .. '/'
        \ 'contains=rtorrentEq,rtorrentContinue,rtorrentCmdName'
        \ 'containedin=rtorrentStatement'
        \ 'nextgroup=' .. group 'skipwhite'

  " in expression
  execute 'syn match rtorrentCommand contained transparent'
        \ '/' .. pat .. '\s*,\%(\s*\\\n\)*' .. '/'
        \ 'contains=rtorrentDelimiter,rtorrentContinue,rtorrentCmdName'
        \ 'containedin=@rtorrentParensANY'
        \ 'nextgroup=' .. group 'skipwhite'

  for [i, arg] in items(a:args)
    call s:mkArg(group, i + 1,
          \ get(arg, 'contains', []),
          \ get(arg, 'nextgroup', []),
          \ get(arg, 'repeat', v:false))
  endfor
endfunction"}}}
function! s:mkArg(namebase, pos, contains, nextgroup, repeat = v:false) abort                   "{{{
  let name = a:pos <= 1 ? a:namebase : (a:namebase .. '__' .. a:pos)
  let contains = a:contains + ['@rtorrentParens']
  let nextgroup = a:repeat ? [name] : a:nextgroup ==# [] ? [a:namebase .. '__' .. (a:pos + 1)] : a:nextgroup
  execute 'syn region' name 'contained skipwhite keepend transparent'
        \ 'start="\S"me=s'
        \ 'matchgroup=rtorrentDelimiter'
        \ 'end=",\%(\s*\\\n\)*"'
        \ 'nextgroup=' .. join(nextgroup, ',')
        \ 'contains=' .. join(contains, ',')
endfunction"}}}

function! s:GetWith(args, key, def, fargs, map = {x -> x}) abort                                "{{{
  let V = get(a:args, a:key, a:def)
  return type(V) == v:t_func ? call(V, a:fargs) : a:map(V)
endfunction "}}}
function! s:GetAs(args, key, def = v:none, type = v:none, fargs = [], map = v:none) abort       "{{{
  let fargs = type(a:fargs) == v:t_list ? a:fargs : [a:fargs]
  if a:type == v:t_string
    return s:GetWith(a:args, a:key, a:def, fargs)
  elseif a:type == v:t_list
    return flatten(s:GetWith(a:args, a:key, a:def, fargs, a:map != v:none ? a:map : {x -> [x]}), 1)
  else
    return s:GetWith(a:args, a:key, a:def, fargs)
  endif
endfunction "}}}

"}}}
" Comments                                                                {{{1

syn region rtorrentComment start=+\_^\s*#+me=e-1 skip=+\n\s*#+ end=+\_$+ keepend fold
      \ contains=@Spell,rtorrentTodo

syn keyword rtorrentTodo FIXME NOTE TODO XXX contained

" Literals (not strings)                                                  {{{1

" Any literal except type or string
syn cluster rtorrentLiteral contains=rtorrentBool,rtorrentNumber,rtorrentSize,rtorrentCtrlChar,rtorrentOctalKey,rtorrentTime,rtorrentInterval

" Number bare without unit suffix: "123", "-300", "1.2346"
syn match   rtorrentNumber   "-\?\<\d\+\%([.]\d\+\)\?\>"  contained

" Size or rate with a unit suffix. "120K", "12534M"
syn match   rtorrentSize     "\c\<\d\+[KMG]\?\>"          contained contains=rtorrentUnit
syn match   rtorrentUnit     "\a\+"                       contained

" Control character (e.g. Ctrl+KEY): "^Q", "^A"
syn match   rtorrentCtrlChar "\^[\x01-\x1F\x21-\x7E]\>"   contained

" 4-digit octal codes can be used to refer to special keys: "5424"
syn match   rtorrentOctalKey "\<\o\{4}\>"                 contained

" Values interpreted as booleans
syn keyword rtorrentBool true false yes no on off enable disable contained

" Types used in e.g. method.insert=.  "simple", "string", "static", "etc."
syn keyword rtorrentType simple string const private value multi rlookup static contained
      \ nextgroup=rtorrentTypeDelim skipwhite

" Time or time interval                                                   {{{2
" ...as recognized by (at least) "schedule="

" "hh:mm[:ss]"
syn match rtorrentTime     "\<\d\+\%(:\d\+\)\{1,2}\>" contained contains=rtorrentTimeHours transparent

" "[dd:]hh:mm[:ss]"
syn match rtorrentInterval "\<\d\+\%(:\d\+\)\{1,2}\>" contained contains=rtorrentTimeHours transparent
syn match rtorrentInterval "\<\d\+\%(:\d\+\)\{3}\>"   contained contains=rtorrentTimeDays  transparent

syn match rtorrentTimeDays      +\d\+:+ contained nextgroup=rtorrentTimeHours   contains=rtorrentTypeDelim
syn match rtorrentTimeHours     +\d\+:+ contained nextgroup=rtorrentTimeMinutes contains=rtorrentTypeDelim
syn match rtorrentTimeMinutes   +\d\++  contained
syn match rtorrentTimeMinutes   +\d\+:+ contained nextgroup=rtorrentTimeSeconds contains=rtorrentTypeDelim
syn match rtorrentTimeSeconds   +\d\++  contained

" Strings                                                                 {{{1

syn match rtorrentEscapeChar "\\." contained

call s:mkNestedStrings('rtorrentString', #{
      \ limit: g:rtorrent_syntax_nested_strings,
      \ contains: ['@Spell', 'rtorrentContinue', 'rtorrentEscapeChar'],
      \})

call s:mkNestedStrings('rtorrentStringEval', #{
      \ limit: g:rtorrent_syntax_nested_strings,
      \ matchgroup: {l -> 'rtorrentStringDelim' .. l},
      \ contains: {l -> [l == 1 ? '@rtorrentRhsTopS' : '@rtorrentRhsTopS' .. l, 'rtorrentEscapeChar']},
      \ options: ['transparent'],
      \})

" Statements / TOP                                                        {{{1

" TOP: Transparent syntax item for one top-level statement. E.g.  "foo = bar\..."
syn region rtorrentStatement start=+\_^\zs[a-zA-Z_]+ skip=+\\\n+ end=+\_$+ contains=rtorrentLhs,@NoSpell keepend transparent fold

" Contained Statement LHS: e.g. method identifier and the "=" -singn.  "foobar ="
syn match  rtorrentLhs +\_^\k\+\s*=\%(\s*\\\n\)*+ contained transparent contains=rtorrentCommand nextgroup=rtorrentRhs skipwhite

" Contained Statement RHS: Accurate hilighting here depends on which command is on the LHS.
syn region rtorrentRhs start=+.+me=s skip=+\\\n+ end=+\_$+ contained keepend transparent contains=@rtorrentRhsTop

" Usual syntax items on right-hand-side of a stmt/method call (either "m = ..." or "(m, ...)" form)
syn cluster rtorrentRhsTop   contains=rtorrentContinue,rtorrentDelimiter,@rtorrentLiteral,rtorrentCommand,@rtorrentParens,rtorrentString1

" Usual syntax items on right-hand-side of a stmt/method call within a literal string.
syn cluster rtorrentRhsTopS  contains=rtorrentContinue,rtorrentDelimiter,@rtorrentLiteral,rtorrentCommand,@rtorrentParensS,rtorrentString2,rtorrentDollar

" Parens and braces                                                       {{{1

" Braces: command lists "{ ... }"
call s:mkNestedParens('rtorrent',  'B', '{', '}', #{limit: g:rtorrent_syntax_nested_braces, contains: ['@rtorrentRhsTop' ]})
call s:mkNestedParens('rtorrentS', 'B', '{', '}', #{limit: g:rtorrent_syntax_nested_braces, contains: ['@rtorrentRhsTopS']})

" Parens: command eval "( <cmd>[, <arg>...] )"
call s:mkNestedParens('rtorrent',  'P', '(', ')', #{limit: g:rtorrent_syntax_nested_parens, contains: ['@rtorrentRhsTop' ]})
call s:mkNestedParens('rtorrentS', 'P', '(', ')', #{limit: g:rtorrent_syntax_nested_parens, contains: ['@rtorrentRhsTopS']})

" Wrapped FunctionList: multi-layered "{( ... )}"
" The lookahead in start= is to avoid matching (some instances of) "{(...), ...}"
" ie. parentheses '()' nested inside braces '{}'
call s:mkNestedParens('rtorrent',  'PF', '{(\%(\%([^{()}]*\)\{-})[^}]\)\@!', ')}', #{limit: g:rtorrent_syntax_nested_flist, contains: ['@rtorrentRhsTop' ]})
call s:mkNestedParens('rtorrentS', 'PF', '{(\%(\%([^{()}]*\)\{-})[^}]\)\@!', ')}', #{limit: g:rtorrent_syntax_nested_flist, contains: ['@rtorrentRhsTopS']})

" Double Parens: deferred command "(( <command>[, <args>...] ))"
call s:mkNestedParens('rtorrent',  'PD', '((', '))', #{limit: g:rtorrent_syntax_nested_dparens, contains: ['@rtorrentRhsTop' ]})
call s:mkNestedParens('rtorrentS', 'PD', '((', '))', #{limit: g:rtorrent_syntax_nested_dparens, contains: ['@rtorrentRhsTopS']})

" Braces, ALL levels; any context
syn cluster rtorrentBracesANY contains=rtorrentS\?B[1-9]\?

" Parens (ANY), ALL levels; ANY context
syn cluster rtorrentParensANY contains=rtorrentS\?P[DF]\?[1-9]\?

" Braces or Parens (ANY), 1st level; NOT WITHIN literal string
syn cluster rtorrentParens    contains=rtorrentB,rtorrentP[DF]\?

" Braces or Parens (ANY), 1st level; INSIDE literal string
syn cluster rtorrentParensS   contains=rtorrentSB,rtorrentSP[DF]\?

" Operators & delimiters                                                  {{{1

" These should be defined fairly late for sufficient priority
syn match rtorrentEq         "="     contained
syn match rtorrentDollar     "\$"    contained
syn match rtorrentContinue   "\\\n"  contained
syn match rtorrentDelimiter  "[,;]"  contained
syn match rtorrentTypeDelim  "[-:|]" contained

" Commands                                                               "{{{1

" "schedule = <name>, <time>, <time>, <command>"
" "method.(insert|set_key|insert.*) = ..."
" "if = <cond>, <then>, <elif_else>"
" "branch = <cond>, <then>, <elif_else>"
" "view.filter_on = STRING[, STRING[, ...]"

syn match rtorrentCommand contained "\%((\s*\)\@24<=\k\+\s*\%(\_$\|,\|\ze)\)" transparent
      \ contains=rtorrentDelimiter
      \ containedin=@rtorrentParensANY

syn match rtorrentCommand contained /\%(\_^\|\%([",{(]\%(\\\n\|\s\)*\)\@24<=\|\$\)\k\+\s*=/ transparent
      \ contains=rtorrentEq,rtorrentDollar

syn match rtorrentCmdName /\k\+/   contained containedin=rtorrentCommand
syn match rtorrentCmdName /"\k\+"/ contained containedin=rtorrentCommand

" Builtin names                                                           {{{2

" Well-known built-in commands get distinct highlight
syn keyword rtorrentCmdNameBuiltIn contained containedin=rtorrentCmdName
      \ print cat value try catch if branch not false and or do less greater equal compare match
      \ import try_import import.return
      \ lua.execute lua.execute.str
      \ method.insert method.insert.value method.insert.bool method.insert.simple method.insert.list
      \ method.erase method.redirect method.get method.set method.has_key method.set_key method.list_keys
      \ log.open_file log.open_file.flush log.open_gz_file log.open_file_pid log.open_gz_file_pid log.append_file log.append_file.flush log.append_gz_file
      \ log.close log.add_output log.execute log.rpc
      \ view.add view.filter view.filter_on view.sort view.sort_new view.sort_current
      \ schedule schedule.remove
      \ execute
      \ execute.throw execute.throw.bg execute.nothrow execute.nothrow.bg
      \ execute.raw execute.raw.bg execute.raw_nothrow execute.raw_nothrow.bg
      \ execute.capture execute.capture_nothrow
      \ execute.system execute.system.nothrow
      \ execute.system.capture execute.system.capture_nothrow
      \ system.has system.pid system.cwd system.cwd.set system.hostname system.env.default system.env system.time system.time_seconds system.time_usecs
      \ convert.date convert.time convert.time_delta convert.elapsed_time
      \ file.append group.insert
      \ elapsed.less elapsed.greater
      \ math.add math.sub math.mul math.div math.mod math.min math.max math.cnt math.avg math.med
      \ d.multicall2 d.multicall.filtered
      \ f.multicall p.multicall t.multicall p.call_target
      \ d.custom d.custom_throw d.custom.set d.custom.if_z d.custom.keys d.custom.items
      \ session.name session.path session.path.set session.use_lock session.save session.on_completion
"}}}

" Placeholders: argument.0 ... argument.3                                 {{{2
syn keyword rtorrentCmdPlaceholder contained containedin=rtorrentCommand
      \ argument.0 argument.1 argument.2 argument.3
"}}}

" Command-specific                                                        {{{2

call s:mkCommands({
      \ 'do': #{args: [
      \   #{contains: ['rtorrentStringEval1'], repeat: v:true},
      \ ]},
      \ 'method.insert': [
      \   #{contains: ['rtorrentCmdName']},
      \   #{contains: ['rtorrentType', 'rtorrentTypeDelim']},
      \   #{contains: ['rtorrentStringEval1', 'rtorrentCommand']},
      \   ],
      \ 'view.filter': #{args: [
      \   #{contains: ['rtorrentString1']},
      \   #{contains: ['rtorrentStringEval1']},
      \   ]},
      \ })

if exists('g:rtorrent_syntax_commands')
  call s:mkCommands(g:rtorrent_syntax_commands)
endif

" syntax sync etc.                                                        {{{1

syntax sync linecont "\\\_$"

syntax sync match rtorrentSynSync groupthere rtorrentComment   "\_^\s*#"
syntax sync match rtorrentSynSync grouphere  rtorrentStatement "\\\@1<!\n\zs\S"

" Include "." in keywords
syn iskeyword @,48-57,192-255,_,.

" highlight                                                               {{{1

" Command Names Arguments:
hi def link rtorrentCmdName            Identifier
hi def link rtorrentCmdNameBuiltIn     Keyword
hi def link rtorrentCmdPlaceholder PreProc

" Strings:
hi def link rtorrentString1 String
hi def link rtorrentString2 Underlined
hi def      rtorrentString3 cterm=underline ctermfg=5 gui=underline guifg=#d33682

" Braces: custom  colors for 2 levels
hi def rtorrentBDelim1   ctermfg=135 guifg=#71A100 gui=bold cterm=bold
hi def rtorrentBDelim2   ctermfg=133 guifg=#437E00 gui=bold cterm=bold

" Parentheses: custom colors for 5 levels
hi def rtorrentPDelim1   ctermfg=105 guifg=#0095CA gui=bold cterm=bold
hi def rtorrentPDelim2   ctermfg=103 guifg=#2aa198 gui=bold cterm=bold
hi def rtorrentPDelim3   ctermfg=167 guifg=#9600D6 gui=bold cterm=bold
hi def rtorrentPDelim4   ctermfg=165 guifg=#4544C9 gui=bold cterm=bold
hi def rtorrentPDelim5   ctermfg=165 guifg=#0800D6 gui=bold cterm=bold

" Double Parentheses: custom colors, 4 levels
hi def rtorrentPDDelim1  ctermfg=167 guifg=#E61052
hi def rtorrentPDDelim2  ctermfg=165 guifg=#C82410 gui=bold cterm=bold
hi def rtorrentPDDelim3  ctermfg=160 guifg=#C21039
hi def rtorrentPDDelim4  ctermfg=162 guifg=#82357E gui=bold cterm=bold

" Function List: single 5
hi def rtorrentPFDelim1  ctermfg=5   guifg=#B87E00 gui=bold cterm=bold
hi def rtorrentPFDelim2  ctermfg=4   guifg=#B86B00 gui=bold cterm=bold
hi def rtorrentPFDelim3  ctermfg=6   guifg=#B85700 gui=bold cterm=bold
hi def rtorrentPFDelim4  ctermfg=5   guifg=#B84200 gui=bold cterm=bold
hi def rtorrentPFDelim5  ctermfg=4   guifg=#B82C00 gui=bold cterm=bold

" Delimiters:
hi def link rtorrentDelimiter        Delimiter
hi def link rtorrentContinue         rtorrentDelimiter
hi def link rtorrentTypeDelim        Operator
hi def link rtorrentEq               Operator
hi def link rtorrentDollar           PreProc
hi def link rtorrentEscapeChar       SpecialChar

" Literal Values Constants:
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

" Comments TODOs:
hi def link rtorrentTodo             Todo
hi def link rtorrentComment          Comment

" OUTRO                                                                   {{{1

let b:current_syntax = 'rtorrent'

let &cpoptions = s:cpo_save
unlet s:cpo_save
