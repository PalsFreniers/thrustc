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

## Reading and writing

`,` and `.` can also be defined, for a given pointer type, with fixed forms:

```text
operator , ptr T <name> -> T as … end
operator strict . T <value> ptr T <address> as … end
```

They replace the reads and writes through a `ptr T`: `,` and `.`, the `,T` and `.T` words, the members of that type read through pointers and the copies of parameters. Inside its own definition, an operator reaches the memory through another pointer type.

@example accessor_operators
