" Vim syntax file for thrust.
if exists('b:current_syntax')
  finish
endif

" Words are separated by whitespace: `\%(^\|\s\)\@<=` starts a word, `\%(\s\|$\)\@=` ends it.
syntax keyword thrustConditional if elif else go
syntax keyword thrustRepeat during
syntax keyword thrustStatement end ret as in at defer try unwrap test assert asm
syntax keyword thrustDefine fn define alloc const struct union enum type alias extern operator strict let peek addin namespace use private
syntax keyword thrustOperator sizeof alignof offsetof offset reset static_assert istype funcall addrof flatout
syntax keyword thrustBoolean true false
syntax keyword thrustConstant null
syntax keyword thrustType int uint ptr bool int8 int16 int32 int64 uint8 uint16 uint32 uint64 float32 float64 str any
syntax match thrustArrow '\%(^\|\s\)\@<=->\%(\s\|$\)\@='
syntax match thrustCast '\%(^\|\s\)\@<=@\S\+'
syntax match thrustEnumerator '\<\h\w*::\h\w*\>'
syntax match thrustNumber '\%(^\|\s\)\@<=[-+]\=\%(0[xX]\x\+\|0[bB][01]\+\|0[oO]\o\+\|0[dD]\d\+\|\d\+\%(\.\d\+\)\=\%([eE][-+]\=\d\+\)\=\|inf\|nan\)\%(\s\|$\)\@='
syntax match thrustCharacter /\%(^\|\s\)\@<='\%(\\.\|[^'\\]\)'/
syntax region thrustString start='"' skip='\\.' end='"C\=' contains=thrustEscape
syntax match thrustEscape '\\.' contained
syntax match thrustDirective '^\s*\zs#\%(if\|elif\|ifdef\|elifdef\|ifndef\|elifndef\|else\|end\|error\|warning\|pragma\)\>'
syntax keyword thrustTodo TODO FIXME XXX NOTE contained
syntax match thrustComment '\%(^\|\s\)\@<=//.*$' contains=thrustTodo,@Spell
syntax region thrustComment start='\%(^\|\s\)\@<=/\*' end='\*/' contains=thrustTodo,@Spell
" `project.phrt` and `lock.phrt`: the blocks and the settings of a project, besides the words of the language.
if expand('%:e') ==# 'phrt'
  syntax keyword thrustProjectBlock project executable static_library shared_library dependency locked
  syntax keyword thrustProjectSetting version main entry optimize unsafe_arrays link_arg platform output path git tag branch commit
  syntax keyword thrustProjectLevel size tiny fast
endif
" Block comments and strings can span lines.
syntax sync fromstart

highlight default link thrustConditional Conditional
highlight default link thrustRepeat Repeat
highlight default link thrustStatement Statement
highlight default link thrustDefine Keyword
highlight default link thrustOperator Operator
highlight default link thrustArrow Operator
highlight default link thrustBoolean Boolean
highlight default link thrustConstant Constant
highlight default link thrustType Type
highlight default link thrustCast Type
highlight default link thrustEnumerator Constant
highlight default link thrustNumber Number
highlight default link thrustCharacter Character
highlight default link thrustString String
highlight default link thrustEscape SpecialChar
highlight default link thrustDirective PreProc
highlight default link thrustTodo Todo
highlight default link thrustComment Comment
highlight default link thrustProjectBlock Structure
highlight default link thrustProjectSetting Function
highlight default link thrustProjectLevel Constant

let b:current_syntax = 'thrust'
