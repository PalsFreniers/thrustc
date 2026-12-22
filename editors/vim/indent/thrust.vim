" Vim indent file for thrust: one level per block that a line leaves open.
if exists('b:did_indent')
  finish
endif
let b:did_indent = 1

setlocal indentexpr=GetThrustIndent(v:lnum)
setlocal indentkeys=0{,0},!^F,o,O,=end,=else,=elif
setlocal autoindent

let b:undo_indent = 'setlocal indentexpr< indentkeys< autoindent<'

if exists('*GetThrustIndent')
  finish
endif

let s:openers = '^\%(if\|during\|define\|alloc\|fn\|const\|struct\|union\|enum\|operator\%(\[.*\)\?\|at\|extern\|static_assert\|let\|peek\)$'
let s:closers = '^\%(end\|else\|elif\)$'

" The words of a line, without its strings, characters and comments.
function! s:Words(lnum) abort
  let line = getline(a:lnum)
  let line = substitute(line, '"\%(\\.\|[^"\\]\)*"', ' ', 'g')
  let line = substitute(line, '''\%(\\.\|[^''\\]\)''', ' ', 'g')
  let line = substitute(line, '\%(^\|\s\)/\*.\{-}\*/', ' ', 'g')
  let line = substitute(line, '\%(^\|\s\)//.*$', '', '')
  return split(line)
endfunction

function! s:InComment(lnum) abort
  return synIDattr(synID(a:lnum, indent(a:lnum) + 1, 1), 'name') ==# 'thrustComment'
endfunction

function! GetThrustIndent(lnum) abort
  " The lines of a block comment keep their indent.
  if s:InComment(a:lnum) && getline(a:lnum) !~# '^\s*\%(//\|/\*\)'
    return -1
  endif
  let prev = prevnonblank(a:lnum - 1)
  while prev > 0 && s:InComment(prev)
    let prev = prevnonblank(prev - 1)
  endwhile
  if prev == 0
    return 0
  endif
  let words = s:Words(prev)
  let depth = 0
  for word in words
    if word =~# s:openers
      let depth += 1
    elseif word ==# 'end'
      let depth -= 1
    endif
  endfor
  " A line that starts with a closer was already moved back, and `else`/`elif` open again.
  if !empty(words) && words[0] =~# s:closers
    let depth += 1
  endif
  let indent = indent(prev) + shiftwidth() * (depth > 0 ? 1 : depth)
  let current = s:Words(a:lnum)
  if !empty(current) && current[0] =~# s:closers
    let indent -= shiftwidth()
  endif
  return max([indent, 0])
endfunction
