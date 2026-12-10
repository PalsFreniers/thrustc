" Vim filetype plugin for thrust.
if exists('b:did_ftplugin')
  finish
endif
let b:did_ftplugin = 1

setlocal commentstring=//\ %s
setlocal comments=s1:/*,mb:*,ex:*/,://
setlocal formatoptions-=t formatoptions+=croql

" matchit: % jumps between a block word, its `elif`/`else` and its `end`.
let b:match_words = '\<\%(if\|during\|define\|alloc\|fn\|const\|struct\|union\|enum\|operator\|at\|extern\|static_assert\|let\|peek\)\>:\<\%(elif\|else\)\>:\<end\>'
let b:match_skip = 's:comment\|string\|character'

let b:undo_ftplugin = 'setlocal commentstring< comments< formatoptions< | unlet! b:match_words b:match_skip'
