# Syntax and blocks

The errors of the structure of the code: blocks, branches, loops and signatures, see [Syntax](syntax), [Control flow](control-flow) and [Macros, constants and functions](definitions).

## E0201: unclosed block or definition

Every block ends with `end`: functions, branches, loops, bindings and `at`, and so do the definitions of macros, constants, structs, unions, enums, allocs and function types. The file ended while one of them was still open.

```thrust
fn main -> int as 0
```

Close the block:

```thrust
fn main -> int as 0 end
```

## E0202: unexpected word

A construct expected a word of some kind at this place, such as a name or a string, and found another kind of word or the end of the file.

```thrust
fn 42 as end
fn main -> int as 0 end
```

Write the expected word, here a name:

```thrust
fn answer as end
fn main -> int as answer 0 end
```

## E0203: declaration inside a function

`fn`, `define`, `const`, `struct`, `union`, `enum`, `type`, `alias`, `extern`, `operator` and `addin` declare names for the whole program, they cannot appear in the body of a function.

```thrust
fn main -> int as
  const LIMIT 10 end
  0
end
```

Declare it outside of the function:

```thrust
const LIMIT 10 end
fn main -> int as 0 end
```

## E0204: code that needs a function

`ret`, `let` and `peek` only exist inside the body of a function.

```thrust
ret
fn main -> int as 0 end
```

Move them into a function:

```thrust
fn main -> int as 0 ret end
```

## E0205: keyword out of place

Some keywords only have a meaning in one construct: `in` ends the names of `let` and `peek`, `as` and `->` belong to signatures and aliases, `strict` to `operator`, `offset` and `reset` to compile time expressions.

```thrust
fn main -> int as 1 in _ 0 end
```

Use the keyword in its construct:

```thrust
fn main -> int as 1 let int one in one end _ 0 end
```

## E0206: go without a condition

`go` ends the condition of `if`, `elif` or `during` and starts the body that runs when the condition is true.

```thrust
fn main -> int as true go end 0 end
```

Start the condition with `if`, `elif` or `during`:

```thrust
fn main -> int as if true go end 0 end
```

## E0207: branch without a go block

`elif` and `else` continue an `if` whose condition has a `go`.

```thrust
fn main -> int as else end 0 end
```

Write the whole branch:

```thrust
fn main -> int as if true go else end 0 end
```

## E0208: end without a block

The `end` does not match any open block. Often an earlier `end` closed the block too soon.

```thrust
fn main -> int as 0 end end
```

Remove the extra `end`:

```thrust
fn main -> int as 0 end
```

## E0209: condition without go

The condition of `if`, `elif` and `during` ends with `go`, then comes the body. Here the block ended without `go`.

```thrust
fn main -> int as if true end 0 end
```

Add `go` after the condition:

```thrust
fn main -> int as if true go end 0 end
```

## E0210: condition that is not a bool

`go` takes the value on the top of the stack as its condition: it must be a `bool`. There is no implicit test against zero.

```thrust
fn main -> int as if 1 go end 0 end
```

Compare the value:

```thrust
fn main -> int as if 1 0 != go end 0 end
```

## E0211: missing as

`type` and `alias` name a type with `as`: `alias <type> as <name>`.

```thrust
alias int Meters
fn main -> int as 0 end
```

Write `as` before the name:

```thrust
alias int as Meters
fn main -> int as 0 end
```

## E0212: unfinished signature

The signature of a function ends with `as`, the one of an `extern` with `end`. The file ended before.

```thrust
fn main -> int
```

Finish the signature and write the body:

```thrust
fn main -> int as 0 end
```

## E0213: invalid signature

A signature lists the typed parameters, then `->` and the types of the results, then `as`. `->` appears at most once and no other keyword is allowed.

```thrust
fn pair -> int -> int as 1 2 end
fn main -> int as 0 end
```

List all the results after a single `->`:

```thrust
fn pair -> int int as 1 2 end
fn main -> int as pair + end
```

## E0214: invalid function name

The name of a function becomes a symbol of the executable: it is made of letters, digits and `_`.

```thrust
fn parse-line as end
fn main -> int as 0 end
```

Rename the function:

```thrust
fn parse_line as end
fn main -> int as parse_line 0 end
```

## E0215: invalid asm block

In a function, `asm` lists its values, `as`, then the lines of assembly as strings, and `end`. Outside of a function, it only holds strings.

```thrust
fn answer -> int as asm -> int as 42 end end
fn main -> int as answer end
```

Write the instruction in a string, and the result as `{ret}`:

```thrust
fn answer -> int as asm -> int as "mov {ret}, 42" end end
fn main -> int as answer end
```

## E0216: invalid name in asm

Each value of an `asm` has its own name, and `{name}` in the text names one of them. A result without a name is `ret`.

```thrust
fn add4 int x -> int as x asm int x -> int as "mov {ret}, {y}" "add {ret}, 4" end end
fn main -> int as 1 add4 end
```

Name a value of the block:

```thrust
fn add4 int x -> int as x asm int x -> int as "mov {ret}, {x}" "add {ret}, 4" end end
fn main -> int as 1 add4 end
```

## E0217: invalid value of asm

A value of `asm` goes in a register: it is an integer, a `bool` or a pointer.

```thrust
struct Pair int a int b end
fn first Pair p -> int as p asm Pair p -> int as "mov {ret}, 0" end end
fn main -> int as 1 2 @Pair first end
```

Pass the members one by one:

```thrust
struct Pair int a int b end
fn first Pair p -> int as p.a asm int a -> int as "mov {ret}, {a}" end end
fn main -> int as 1 2 @Pair first end
```
