# Types

## Numbers

| Type | Size |
| --- | --- |
| `int8 int16 int32 int64` | Signed integers of 8 to 64 bits. |
| `uint8 uint16 uint32 uint64` | Unsigned integers. |
| `int`, `uint` | The size of the word of the target. `int` is the same type as `int64` on 64 bits targets and as `int32` on 32 bits ones. |
| `float32`, `float64` | IEEE floats. |
| `bool` | `true` or `false`, stored in a byte. |

@example integers

## Conversions

A value converts implicitly when nothing can be lost:

- an integer to a wider integer that holds all of its values (`int8` to `int32`, `uint8` to `int16`, but not `int8` to `uint32`);
- a value known while compiling (a literal, a constant, an enumerator) to any integer type where it fits;
- `float32` to `float64`, and a known `float64` to `float32` when it is in its range;
- `ptr` to `ptr T` and back.

These conversions apply to the operands of operators, to the arguments and results of functions, and to `let` and `peek`. The branches of `if` must agree exactly.

Every other conversion is a cast: `@T` converts to `T`, and `@ptr(T)` to a pointer to `T`. A composite type, such as `ptr ptr int` or a function type, gets a name with `alias` to be cast to. Casting to a narrower integer wraps around. Casting a float to an integer saturates, and NaN gives 0.

## Floats

The operators of floats are `+ - * / [+] [-]` and the comparisons. An operator with an integer and a float converts the integer to the float. There is no remainder, bit operation or shift on floats. Comparisons follow IEEE: NaN is equal to nothing. `[+]` and `[-]` give the operand that is not NaN.

@example floats

The same computation gives the same bits on the five Linux targets, but for the sign of a NaN. On `linux-x86` it needs a processor with SSE2, such as a Pentium 4 or a later one, and on `linux-riscv32` one with the extensions F and D.

On the other targets, floats need a floating point unit: without one, as on `elf-riscv32`, the operators of floats call functions such as `__muldf3`, that the program must be linked with.

## Names for types

- `alias <type> as <name>` gives another name to the same type. They convert freely.
- `type <type> as <name>` makes a **distinct** type with the representation of `<type>`. Only a cast converts between them. Two values of the type combine with the operators of its source and give the type again, comparisons give a `bool`.
- `model <name> has … end` lists methods: its values hold a value of any type that has them, see [Models](models).

@example nominal

## Strings

`str` is a struct of two members, `len` (a `uint`) and `data` (a `ptr uint8`). A string literal is a `str`, one value on the stack; `flatout` gives its length then its address, and `n p @str` makes one. While compiling, strings only support `=` and `!=`.

@example strings

## Pointers

`ptr` is an address of bytes, `ptr T` an address of `T` values, see [Memory](memory). Pointers of the same type compare. `array T` is a view of elements, see [Structs, unions and arrays](aggregates), and `fn … end` a function pointer, see [Function pointers](function-pointers). `va_list` holds values of any types with their types, see [Variadic functions](variadics).
