# Generics

## Generic functions

```text
fn <name>[<parameter>,…] <signature> as <body> end
```

A generic function takes type parameters between brackets: `fn max[T]`, `fn swap[A,B]`. A parameter can want models, `fn max[T is Ordered]`: its types must satisfy them (see [Models](models)). In its signature and its body, a parameter is a type: it declares parameters and bindings, and works with `sizeof`, `alignof`, the casts `@T` and `@ptr(T)`, the words `,T` and `.T`, and `istype`. A parameter cannot have the name of a type, a function or another definition, nor of a word of the language.

## Instances

`<name>[<type>,…]` gives the types, in the order of the parameters: `3 7 max[int]` calls `max` with `T` as `int`, and `addrof max[int]` gives its address. The types are always written, they are not guessed from the stack.

A type is written as in the casts: a name (a built-in type, a struct, an enum, a `type` or an `alias`, with its namespaces: `Box[geo::Point]`), `ptr(T)` for a pointer and `array(T)` for a view, for example `max[ptr(Point)]`. Other composite types, such as function types, get a name with `alias`.

@example generics

Each list of types compiles the function once, as a separate function named with its types, such as `max[int]`. Two lists that name the same types share it: `max[int]` and `max[int64]` are the same function on 64 bits targets. The instances are compiled after the file, so they see every name of the program.

## Generic structs and unions

```text
struct <name>[<parameter>,…] <members> end
union <name>[<parameter>,…] <members> end
```

declare a family of types. `Pair[int,float64]` is a type wherever a type is written: parameters, bindings, members, `alloc`, `sizeof`, casts such as `@ptr(Pair[int,int])`, the words `,Pair[int,int].first` and `.Pair[int,int].first`, and the types of other instances, such as `swap[Pair[int,int],int]`. A generic struct is never used without its types.

@example generic_types

An instance is made at its first use, since its size is needed right away: its members see the names declared before that use. A member can be a pointer to the instance itself, such as `ptr Node[T]`, but not the instance itself, whose size would be infinite. A generic function can take and give instances that use its parameters, such as `Pair[A,B]`.

## Constant parameters

A parameter written as a type then a name, `[T,uint N]`, is a constant: an instance gives it a value known while compiling, as the expression of a `const`, spaces allowed between the brackets: `Stack[int,16]`, `Stack[int, SIZE 2 *]`. Its type is an integer, `bool` or an enum ([E1009](errors/generics)), and the value must fit it ([E1010](errors/generics)). The instance is named with the value, so `Stack[int,8]` and `Stack[int, 4 2 *]` are the same type.

In the generic, the parameter is a constant: it pushes its value, and works in the compile time expressions, the sizes of `alloc` and the types of other instances, `Stack[T, N 2 *]`. The methods of a generic struct name it without its type: `fn Stack[T,N]:push`.

@example generic_constants

## Packs of types

```text
fn <name>[…,T...] … T... <values> … as … end
```

The last parameter can be a pack, `T...`: it takes the remaining types, 0 or more, as in `show[]` and `show[int,str]`, and wants no model ([E1005](errors/generics)). A pack is not a type ([E1011](errors/generics)), it is used in four ways:

- `T... values` in a signature is one parameter for each type, named `values.0`, `values.1`…, and the word `values` pushes them all, the last on top: `va_init values end` makes a `va_list` of them. After `->`, `T...` is one result for each type.
- `each T v in values go … end` compiles its body once for each value, from the first: `T` is the type of the value and `v` the value, bound as by `let`.
- `T...` between brackets passes the types on: `values show[T...]`, `Tuple[int,T...]`.
- `countof T` is the number of the types, known while compiling: in the code, `static_assert` and the sizes.

In a struct or a union, `T... items` is one member for each type, `items.0`, `items.1`…, read as `pair.items.0` or `,Tuple[int,str].items.1`. `each` and `countof` only take the packs of a generic ([E1012](errors/generics)).

@example generic_packs

Operators can be generic too, `operator[T]`: see [generic operators](operators).

## Checks

At the declaration, the compiler checks the type parameters and the blocks of the function. The rest is checked for each instance, as if the function were written with its types: `a b >` must be valid for the types given. An error in an instance shows where the instance comes from, with a note `instantiated from max[int]`. A generic function that is never used is not checked further. `static_assert` with `istype` can require a type.

A generic function can use other generic functions, and itself with other types. The nesting of instances, of functions and of types, is limited like the expansions of macros, by the limit of the file that declares the generic (see `-E` and `#pragma expansion_limit`).
