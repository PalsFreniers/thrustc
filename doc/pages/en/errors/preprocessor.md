# Preprocessor and literals

The errors and warnings of the literals and of the directives, see [Syntax](syntax) and [Preprocessor](preprocessor).

## E0101: unclosed string literal

A string starts at a `"` and ends at the next `"` that is not escaped. A string can span several lines, so the file ended before its closing quote.

```thrust
fn main -> int as "hello _ _ 0 end
```

Close the string:

```thrust
fn main -> int as "hello" _ _ 0 end
```

## E0102: unclosed character literal

A character starts at a `'` and ends at the next `'` of the same line.

```thrust
fn main -> int as 'a _ 0 end
```

Close the character:

```thrust
fn main -> int as 'a' _ 0 end
```

## E0103: character literal of several bytes

A character literal holds a single byte, its value is the code of that byte. A character outside of ASCII, such as `é`, takes several bytes in UTF-8.

```thrust
fn main -> int as 'ab' _ 0 end
```

Use a string for several bytes:

```thrust
fn main -> int as "ab" _ _ 0 end
```

## E0104: literal out of range

An integer literal is an `int`, or a `uint` when it only fits in a `uint`. These types are as wide as the words of the target: 64 bits on `linux-x64`, 32 bits on `linux-x86`. No literal can go beyond 64 bits.

```thrust
fn main -> int as 99999999999999999999 _ 0 end
```

Use a value that fits, or compute it:

```thrust
fn main -> int as 9999999999 _ 0 end
```

## E0105: unclosed condition

Every `#if`, `#ifdef` and `#ifndef` ends with an `#end` in the same file.

```thrust
#if BITS 64 =
fn main -> int as 0 end
```

Close the condition:

```thrust
#if BITS 64 =
fn main -> int as 0 end
#end
```

## E0106: directive without a matching #if

`#elif`, `#else` and `#end` continue a condition that `#if`, `#ifdef` or `#ifndef` opened in the same file.

```thrust
fn main -> int as 0 end
#end
```

Remove the directive, or open the condition:

```thrust
fn main -> int as 0 end
```

## E0107: branch after #else

`#else` is the last branch of a condition: an `#elif` or a second `#else` cannot follow it.

```thrust
#if BITS 32 =
fn main -> int as 32 end
#else
fn main -> int as 0 end
#elif BITS 16 =
fn main -> int as 16 end
#end
```

Put the `#elif` branches before `#else`:

```thrust
#if BITS 32 =
fn main -> int as 32 _ 0 end
#elif BITS 16 =
fn main -> int as 16 _ 0 end
#else
fn main -> int as 0 end
#end
```

## E0108: directive without a name

`#ifdef`, `#ifndef`, `#elifdef` and `#elifndef` test whether a name is defined, they need that name.

```thrust
#ifdef 42
#end
fn main -> int as 0 end
```

Give the name to test:

```thrust
#ifdef FAST
#end
fn main -> int as 0 end
```

## E0109: unexpected word after a directive

`#ifdef` and its variants take a single name, and `#else` and `#end` stand alone on their line.

```thrust
#ifdef FAST SMALL
#end
fn main -> int as 0 end
```

Nest the conditions to test several names:

```thrust
#ifdef FAST
#ifdef SMALL
#end
#end
fn main -> int as 0 end
```

## E0110: condition without an expression

`#if` and `#elif` evaluate the compile time expression written after them, on the same line.

```thrust
#if
#end
fn main -> int as 0 end
```

Write the condition:

```thrust
#if BITS 64 =
#end
fn main -> int as 0 end
```

## E0111: unexpected word in a condition

The expression of `#if` and `#elif` ends with its line, or earlier with an `end`. The words after that `end` are not part of the condition.

```thrust
#if BITS 64 = end true
#end
fn main -> int as 0 end
```

Remove the words after `end`, and combine conditions with `&` and `|`:

```thrust
#if BITS 64 = true &
#end
fn main -> int as 0 end
```

## E0112: condition that is not a bool

The expression of `#if` and `#elif` must give a `bool`. There is no implicit test against zero.

```thrust
#if BITS
#end
fn main -> int as 0 end
```

Compare the value:

```thrust
#if BITS 0 !=
#end
fn main -> int as 0 end
```

## E0113: #error directive

`#error "message"` stops the compilation with that message. It is meant to be inside a condition, to reject a configuration.

```thrust
#error "this program needs a 64 bit target"
fn main -> int as 0 end
```

Put it in the branch that must not be compiled:

```thrust
#if BITS 64 !=
#error "this program needs a 64 bit target"
#end
fn main -> int as 0 end
```

## E0114: directive without a string

`#error` and `#warning` take a single string, their message.

```thrust
#error not supported
fn main -> int as 0 end
```

Write the message between quotes, usually in a condition:

```thrust
#if BITS 16 =
#error "not supported"
#end
fn main -> int as 0 end
```

## E0115: pragma without a name

`#pragma` is followed by the name of a pragma: `multiple`, `deprecated`, `link_arg`, `inline`, `noinline`, `export`, `internal`, `pack`, `expansion_limit` or `entry`.

```thrust
#pragma 4
fn main -> int as 0 end
```

Name the pragma:

```thrust
#pragma inline
fn main -> int as 0 end
```

## E0116: wrong arguments for a pragma

Each pragma takes a fixed form, see [Preprocessor](preprocessor): `#pragma inline` takes nothing, `#pragma deprecated` takes a string, `#pragma pack` an optional number.

```thrust
#pragma inline always
fn main -> int as 0 end
```

Write the pragma in its form:

```thrust
#pragma inline
fn main -> int as 0 end
```

## E0117: conflicting pragmas

A function cannot be inlined always and never.

```thrust
#pragma inline
#pragma noinline
fn twice int n -> int as n 2 * end
fn main -> int as 1 twice _ 0 end
```

Keep one of them:

```thrust
#pragma inline
fn twice int n -> int as n 2 * end
fn main -> int as 1 twice _ 0 end
```

## E0118: invalid symbol name

The symbol of `#pragma export` is the name that the linker sees. It is made of letters, digits, `_`, `.` and `$`, and it is not empty.

```thrust
#pragma export "add-numbers"
fn add int a int b -> int as a b + end
fn main -> int as 1 2 add _ 0 end
```

Use a valid symbol:

```thrust
#pragma export "add_numbers"
fn add int a int b -> int as a b + end
fn main -> int as 1 2 add _ 0 end
```

## E0119: invalid alignment for #pragma pack

The members of a packed struct are aligned to at most 1, 2, 4, 8 or 16 bytes.

```thrust
#pragma pack 3
struct Pair int8 a int b end
fn main -> int as 0 end
```

Use one of these alignments:

```thrust
#pragma pack 4
struct Pair int8 a int b end
fn main -> int as 0 end
```

## E0120: invalid expansion limit

The limit of `#pragma expansion_limit` counts how deep macros and includes nest. It is a number from 1 to 2147483647.

```thrust
#pragma expansion_limit 0
fn main -> int as 0 end
```

Use a positive limit:

```thrust
#pragma expansion_limit 100
fn main -> int as 0 end
```

## E0121: expansion limit exceeded

A macro that uses itself, or an include that includes itself again, never ends. The compiler stops when the nesting reaches the limit, 1000 by default.

```thrust
define countdown countdown end
fn main -> int as countdown 0 end
```

Remove the recursion. When a deep nesting is wanted, raise the limit with `#pragma expansion_limit` or `-E`:

```thrust
define zero 0 end
fn main -> int as zero end
```

## E0122: unclosed block comment

A block comment starts at a word that begins with `/*` and ends at the next `*/`. Block comments do not nest, so the file ended before the `*/`.

```thrust
/* the entry point
fn main -> int as 0 end
```

Close the comment:

```thrust
/* the entry point */
fn main -> int as 0 end
```

## E0123: invalid priority

The priority of `#pragma atinit` and `#pragma atexit` is a number or an integer constant from 0 to 65535. Without one, it is 65535.

```thrust
fn close as end
#pragma atexit close 70000
fn main -> int as 0 end
```

Give a priority in the range:

```thrust
fn close as end
#pragma atexit close 100
fn main -> int as 0 end
```

## E0124: caller_place without a place

The function of `#pragma caller_place` receives the place of its calls in its last parameter, which must be a `str`.

```thrust
#pragma caller_place
fn trace int n as end
fn main -> int as 1 trace 0 end
```

Add the parameter as the last one:

```thrust
#pragma caller_place
fn trace int n str place as end
fn main -> int as 1 trace 0 end
```

## E0125: address of a function that takes the place of its calls

A call through a function pointer has no place to give, so a function of `#pragma caller_place` has no address.

```thrust
#pragma caller_place
fn trace str place as end
fn main -> int as addrof trace _ 0 end
```

Take the address of a function that calls it:

```thrust
#pragma caller_place
fn trace str place as end
fn traced as trace end
fn main -> int as addrof traced _ 0 end
```

## E0126: noreturn function that returns

A function of `#pragma noreturn` must end every path with a call to another function that does not return, or with a loop that never ends.

```thrust
#pragma noreturn
fn stop as end
fn main -> int as 0 end
```

End it with a call that does not return:

```thrust
addin "std/os"
#pragma noreturn
fn stop as 1 std::os::exit end
fn main -> int as if #v.len 1 @uint > go stop end 0 end
```

## W0101: #warning directive

`#warning "message"` prints that message as a warning, the compilation goes on.

```thrust
#warning "this code is slow"
fn main -> int as 0 end
```

Put it in a condition, or remove it once it is handled:

```thrust
#if BITS 16 =
#warning "this code is slow"
#end
fn main -> int as 0 end
```

## W0102: unknown pragma

The pragma is ignored. The compiler suggests the closest known pragma.

```thrust
#pragma inlined
fn main -> int as 0 end
```

Use a known pragma:

```thrust
#pragma inline
fn main -> int as 0 end
```

## W0103: pragmas that the declaration does not take

`export`, `inline`, `noinline` and `internal` apply to functions, and `pack` to structs and unions. The others are ignored.

```thrust
#pragma inline
const LIMIT 10 end
fn main -> int as 0 end
```

Remove the pragmas that do not apply:

```thrust
const LIMIT 10 end
fn main -> int as 0 end
```

## W0104: pragmas before something else than a declaration

A pragma applies to the declaration that follows it: `fn`, `extern`, `define`, `const` or `struct`. Before anything else, it is ignored.

```thrust
#pragma inline
alloc int counter 1 end
fn main -> int as 0 end
```

Put the pragma right before its declaration:

```thrust
alloc int counter 1 end
#pragma inline
fn main -> int as 0 end
```

## W0105: deprecated name

The function, macro or constant was declared after `#pragma deprecated "message"`. The warning shows that message, which usually names the replacement.

```thrust
#pragma deprecated "use add"
fn plus int a int b -> int as a b + end
fn main -> int as 1 2 plus _ 0 end
```

Use the replacement:

```thrust
fn add int a int b -> int as a b + end
fn main -> int as 1 2 add _ 0 end
```

## W0106: pragma given twice

A pragma given twice before the same declaration changes nothing the second time; for `deprecated`, `export` and `pack`, which take a value, the last one is used.

```thrust
#pragma inline
#pragma inline
fn one -> int as 1 end
fn main -> int as one 1 - end
```

Give each pragma once:

```thrust
#pragma inline
fn one -> int as 1 end
fn main -> int as one 1 - end
```
