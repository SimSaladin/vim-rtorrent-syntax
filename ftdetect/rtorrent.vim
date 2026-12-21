" vint: -ProhibitAutocmdWithNoGroup
" ==============================================================================
" Vim ftdetect file
" Language: rTorrent configuration language ('rtorrent')
" Original Author: Samuli Thomasson <https://github.com/SimSaladin>
" ==============================================================================
let s:cpo_save = &cpoptions
set cpoptions&vim

au BufRead,BufNewFile *.rtorrent.rc{,.include}           setfiletype rtorrent
au BufRead,BufNewFile _rtlocal.rc                        setfiletype rtorrent

au BufRead,BufNewFile */etc/rtorrent/*.rc{,.include}     setlocal filetype=rtorrent
au BufRead,BufNewFile */.config/rtorrent/*.rc{,.include} setlocal filetype=rtorrent
au BufRead,BufNewFile */.rtorrent{,.d}/*.rc{,.include}   setlocal filetype=rtorrent
au BufRead,BufNewFile */rtorrent/*.rc{,.include}         setlocal filetype=rtorrent

let &cpoptions = s:cpo_save
unlet s:cpo_save
