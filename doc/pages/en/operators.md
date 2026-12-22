# Operators

## Defining operators

```text
operator [strict] <symbol> <type> <name> <type> <name> -> <type> as <body> end
operator <symbol> <type> <name> -> <type> as <body> end
```

A program can give a meaning to `+ - * / % << >> & | ^ = != < > <= >= [+] [-]`, and to the unary `~` and `!`, for types where the compiler has none: structs, types made with `type`, unions and so on. An operator is a function that the compiler calls when the types on the stack are exactly those of its parameters.

- Without `strict`, a binary operator also works with its operands in the other order.
- With `strict`, the order is the one of the parameters.
- Comparisons must return a `bool`.
- Defining an operator twice, or an operator that already exists for those types, is an error.
- An operator of the program cannot be used while compiling.

@example operators

## Generic operators

```text
operator[T] [strict] <symbol> <type> <name> … -> <type> as <body> end
```

The type parameters follow the keyword, as those of a [generic function](generics): `[T,U]`, `[T is Ordered]`, `[T,uint N]`, but no pack. Every operator can be generic, `at`, `,` and `.` too. Nothing gives the types at the use: they are found from the operands on the stack.

- At least one operand names a generic struct or union, such as `Box[T]` or `ptr List[T]`, and each parameter is in the type of an operand.
- An operator written for exactly the types, such as `Box[bool]`, comes before the generic ones. Two generic operators that take the same operands are an error where they are used.
- The body is checked for each set of types, where the operator is used first.

@example generic_operators

## Reading and writing

`,` and `.` can also be defined, for a given pointer type, with fixed forms:

```text
operator , ptr T <name> -> T as … end
operator strict . T <value> ptr T <address> as … end
```

They replace the reads and writes through a `ptr T`: `,` and `.`, the `,T` and `.T` words, the members of that type read through pointers and the copies of parameters. Inside its own definition, an operator reaches the memory through another pointer type.

@example accessor_operators

## Indexing

```text
operator at <type> <container> <type> <index> … -> <type> … as <body> end
```

`at` indexes arrays by integers. A program can define it for its own containers, and for other indices of an array, such as a `str`: `at <container> <index> … end` then calls the operator that takes the values left between `at` and `end`.

- The first parameter is the container, the others are the indices: one or more, of any type.
- It returns one or more values of any type. With a `ptr T`, `,` and `.` read and write the element after `end`.
- The container has exactly the type of the parameter: an operator on `ptr Grid` does not take a `Grid`. The indices convert as the arguments of a function, so `at grid 1 2 end` works with `uint` indices.
- An operator of exactly the types on the stack comes first. When several others could convert the indices, it is an error: cast them.
- The order is always the one of the parameters: `strict` is accepted and changes nothing.
- The operator checks its own bounds. `items`, `range`, `view` and `.*` stay for the arrays.

@example operator_at
