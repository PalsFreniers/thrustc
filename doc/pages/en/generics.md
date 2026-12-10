# Generics

## Generic functions

```text
fn <name>[<parameter>,…] <signature> as <body> end
```

A generic function takes type parameters between brackets, written without spaces: `fn max[T]`, `fn swap[A,B]`. In its signature and its body, a parameter is a type: it declares parameters and bindings, and works with `sizeof`, `alignof`, the casts `@T` and `@ptr(T)`, the words `,T` and `.T`, and `istype`. A parameter cannot have the name of a type, a function or another definition, nor of a word of the language.

## Instances

`<name>[<type>,…]` gives the types, in the order of the parameters: `3 7 max[int]` calls `max` with `T` as `int`, and `addrof max[int]` gives its address. The types are always written, they are not guessed from the stack.

A type is written as in the casts: a name (a built-in type, a struct, an enum, a `type` or an `alias`), `ptr(T)` for a pointer and `array(T)` for a view, for example `max[ptr(Point)]`. Other composite types, such as function types, get a name with `alias`.

@example generics

Each list of types compiles the function once, as a separate function named with its types, such as `max[int]`. Two lists that name the same types share it: `max[int]` and `max[int64]` are the same function on 64 bits targets. The instances are compiled after the file, so they see every name of the program.

## Checks

At the declaration, the compiler checks the type parameters and the blocks of the function. The rest is checked for each instance, as if the function were written with its types: `a b >` must be valid for the types given. An error in an instance shows where the instance comes from, with a note `instantiated from max[int]`. A generic function that is never used is not checked further. `static_assert` with `istype` can require a type.

A generic function can use other generic functions, and itself with other types. The nesting of instances is limited like the expansions of macros, by the limit of the file that declares the function (see `-E` and `#pragma expansion_limit`).
