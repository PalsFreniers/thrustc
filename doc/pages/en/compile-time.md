# Compile time

## Compile time expressions

Constants, sizes of `alloc`, values of enumerators, `static_assert` and `#if` are evaluated while compiling. They can use literals, constants, enumerators, the stack words, the arithmetic and comparison operators, casts, `sizeof`, `alignof`, `offsetof`, `typeid`, `istype` and `offset`/`reset`. Floats are evaluated as at run time, and strings only compare with `=` and `!=`. An operator defined by the program cannot be used.

## Layout queries

| Word | Pushes |
| --- | --- |
| `sizeof <type>` | The size of the type in bytes. |
| `alignof <type>` | Its alignment. |
| `offsetof <type> <member>` | The offset of a member, `pos.x` for a nested one. |

## static_assert

```text
static_assert "<message>" <expression> end
```

stops the compilation with the message when the expression is `false`. It works at the top of a file and inside functions.

@example compile_time

@example assert_error

## istype

`istype <name> <type>` pushes `true` when the name (a constant, an `alloc`, a parameter or a binding) has that type. On a binding of type `any`, it is decided once the type is known, and the false branch of an `if` that it controls is not compiled.
