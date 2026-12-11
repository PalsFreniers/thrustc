# Macros, constants and functions

## Macros

```text
define <name> <words> end
```

A macro is replaced by its words where it is used. Macros can use other macros, and the expansions are limited (1000 by default, see `-E` and `#pragma expansion_limit`) so that a recursive macro is reported instead of looping.

@example macros

## Constants

```text
const <name> <compile time expression> end
```

The expression is evaluated while compiling and must leave exactly one value: an integer, a float, a `bool`, a pointer or a `str`. See [Compile time](compile-time) for what it can use.

`offset` and `reset` number constants: `n offset` gives the value of a counter, then adds `n` to it, and `reset` gives the counter and sets it back to 0.

@example constants

## Functions

```text
fn <name> <type> <parameter> … [-> <type> …] as <body> end
```

The parameters are taken from the stack in order: the last parameter is the top of the stack. In the body, the name of a parameter pushes its value. The body must leave the results, which are also in order, the last one on top. Calls convert the arguments and the results with the implicit conversions of [Types](types).

@example functions

- `main`, with the signature `fn main -> int as`, is the entry point, and its result is the exit code. `-e` or `#pragma entry` choose another function.
- `#pragma atinit` and `#pragma atexit` run functions before `main` and when the program ends, see [Preprocessor](preprocessor#start-and-exit).
- `addrof <parameter>` gives the address of a copy of the parameter, see [Memory](memory).
- Functions use the C ABI, so they can be called from C and call C.

## External functions

```text
extern <name> <type> … [-> <type> …] end
```

declares a function that is defined elsewhere, in C or in a library given with `-z` or `#pragma link_arg`. It is called like any function, and `addrof` gives its address.

## Includes

`addin "name"` includes the file `name.thrt`, once even if it is included several times (`#pragma multiple` in a file lets it be included again). A name that starts with `.` is relative to the current file, for example `addin "./parts/math"`. Other names are searched in the directories given with `-I`.
