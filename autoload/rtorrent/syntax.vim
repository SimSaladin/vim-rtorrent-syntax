" ==============================================================================
" ~/vim-rtorrent-syntax/autoload/rtorrent/syntax.vim
" First Created: 23 Dec 2026
" Original Author: Samuli Thomasson <samuli.thomasson@pm.me>
" ==============================================================================
scriptencoding utf-8

function! rtorrent#syntax#slashes(n) abort                               "{{{
  return a:n <= 0 ? '' : a:n == 1 ? '\\' : ('\\\{'..a:n..'}')
endfunction "}}}

function! rtorrent#syntax#newcache(state) abort                          "{{{
  let x = copy(s:syncache)
  let x['state'] = a:state
  let x['loaded_groups'] = {}
  let x['cache_hits'] = 0
  return x
endfunction "}}}

function! rtorrent#syntax#region(name, opts) abort                       "{{{
  " Define a region via a dict/lists object. Returns the ex-string to create
  " it, ready for :execute.

  let cmd = 'syn region ' .. a:name
  let cmd ..= ' ' .. get(a:opts, 'options', {})->map({k,v -> v ? (' ' .. k) : ''})->values()->join()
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
        let cmd ..= type(v) == v:t_string ? $' {k}=/{v}/' : $' {k}=/{v[0]}/{join(v[1:], ',')}'
      endif
    endfor
  endfor
  return cmd
endfunction "}}}

let s:syncache = {}

function! s:syncache.load_cached(it) abort                               "{{{
  if exists('self.loaded_groups[a:it.name]')
    return
  endif
  for name in reverse(a:it.needed)
    if exists('self.loaded_groups[name]')
      continue
    endif
    let cached = self.state.lookupSynCache(name)
    if !empty(cached)
      exe cached.script
      let self.loaded_groups[name] = 1
      let self.cache_hits += 1
    else
      throw 'Error: expected to find in cache but did not: ' .. name
    endif
  endfor
  exe a:it.script
  let self.loaded_groups[a:it.name] = 1
  let self.cache_hits += 1
endfunction "}}}
