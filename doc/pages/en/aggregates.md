# Structs, unions and arrays

## Structs

```text
struct <name> <type> <member> … end
```

A struct groups values. On the stack, it is the cells of its members, the last member on top. Members are aligned and the size includes the final padding. `#pragma pack` before the struct removes the padding, and `#pragma pack N` limits the alignment to `N`.

@example structs

`sizeof`, `alignof` and `offsetof <struct> <member>` give the layout. A struct can contain a pointer to itself, but not itself.

## Arrays

An array member is declared with `alloc` inside a struct or a union, with at most 4096 elements:

```text
struct Grid alloc int cells 4 end int tag end
```

Arrays are used through **views**: `array T` is a length (`len`, a `uint`) and the address of the elements (`data`, a `ptr T`), with `data` on top. An `alloc` of several elements and an array member push a view. A function takes a view as `array T`.

| Word | Effect |
| --- | --- |
| `at <array> <index> end` | Pushes a `ptr T` to the element. |
| `a.len`, `a.data` | The length and the address. |
| `a.items.2` | The element 2, the index written as a number. |
| `a.*` | Pushes every element, the last one on top. |
| `a.range [ start : stop : step ]` | Pushes some elements, as Python slices do. |
| `a.view [ start : stop ]` | Pushes a view of a part of the array. |

In `range` and `view`, a bound can be omitted and a negative bound counts from the end. `range` takes values known while compiling and needs an array whose length is known (an `alloc` or an array member), because the number of cells it pushes must be known. `view` takes values computed at run time, works on any view and has no step.

`a.items.2` is a shorthand for `at a 2 end ,`, on an `alloc`, a view and an array member: `s.cells.items.2`, `p.cells.items.2` through a pointer, `,Grid.cells.items.2` and `.Grid.cells.items.2` to write it. It goes on into the members of the element, `s.corners.items.1.x`, and `addrof a.items.2` is its address. An array member also has `len` and `data`: `s.cells.len` is its length, known while compiling.

A program gives `at` to its own types with [`operator at`](operators).

@example arrays

`at`, `items` and `view` check their bounds. When the values are known while compiling, an index out of the array is a compilation error. Otherwise the program stops at run time: on Linux it writes `<file>:<line>:<column>: index 7 out of the bounds of 4 elements`, or `range 1..6` for `view`, on the standard error after the functions of `#pragma atexit`, and exits with the code 101; without a system, it stops on an invalid instruction. `--unsafe-arrays` removes the run time checks, and the compilation errors become warnings. Moving a `data` pointer with `+` is never checked.

@example bounds_error

## Unions

```text
union <name> <type> <member> … end
```

All the members of a union share the same bytes, and its size is the size of its largest member. On the stack, a union is a single cell. It is made from the cells of one of its members, with their exact types, wherever a union is expected: arguments, results, `let`, `peek` and `.`. When several members match, the one with the most cells is taken, and a tie between different types is an error. `u.member` reads the bytes of the union as that member.

@example unions

@example union_error
