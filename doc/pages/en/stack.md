# The stack

Every word takes its arguments from the top of the stack and pushes its results. In this documentation, *top* is the last value pushed, and the arguments of a word are given in the order they are pushed: `a b -` computes `a - b`.

## Stack words

| Word | Before | After |
| --- | --- | --- |
| `dup` | `a` | `a a` |
| `<>` | `a b` | `b a` |
| `_` | `a` | |
| `<+>` | `a b` | `a b a` |
| `<->` | `a b c` | `b c a` |
| `<<>>` | `a b c d` | `c d a b` |

Each letter is one value, whatever its type: a struct, a `str` or an `array` moves whole. `flatout` replaces it by its members, see [Structs, unions and arrays](aggregates).

@example stack_words

## Arithmetic and logic

| Words | Operation |
| --- | --- |
| `+ - * / %` | Addition, subtraction, multiplication, division, remainder. |
| `<< >>` | Shifts. `>>` is arithmetic on a signed type. The count is taken modulo the width. |
| `& \| ^` | Bitwise and, or, exclusive or. On `bool`, logical and, or, exclusive or. |
| `~` | Bitwise not. |
| `!` | Logical not of a `bool`. |
| `= != < > <= >=` | Comparisons, they push a `bool`. |
| `[+] [-]` | Maximum and minimum. |

@example arithmetic

Integer arithmetic wraps around. Division, remainder, shifts to the right, comparisons, maximum and minimum follow the sign of the type. The two operands of an operator must have the same type, or one must convert implicitly to the other, see [Types](types).

## Memory words

`,8 ,16 ,32 ,64` read an unsigned integer of that many bits at the address on top of the stack, and `.8 .16 .32 .64` write the value below the address. The typed reads and writes `,` and `.` are described in [Memory](memory).

## System calls

On Linux, `call0` … `call6` make a system call with 0 to 6 arguments. The number of the call is on top of the stack, its first argument just below it, and so on. They push the result as an `int`. An argument is an integer or an address: `flatout` gives the length and the address of a `str`.

```text
len data 1 SYS_WRITE call3   // write(1, data, len)
```
