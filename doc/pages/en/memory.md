# Memory

## alloc

```text
alloc <type> <name> [<count>] end
alloc any <name> <bytes> end
```

`alloc` reserves memory: global memory at the top of a file, memory in the frame of the function inside a function. The memory is not initialised. The count is a compile time expression of at least 1:

- with one element (or no count), the name pushes a `ptr T`;
- with more elements, the name pushes an `array T` view of them, see [Structs, unions and arrays](aggregates);
- `alloc any` reserves bytes and the name pushes a `ptr`.

## Reading and writing

`,` reads the value that a `ptr T` points to and `.` writes the value below the address. A struct is read and written member by member. `+` and `-` move a `ptr T` by elements, `ptr T ptr T -` counts the elements between two pointers. A `ptr` moves by bytes, and `,8` … `.64` read and write it.

@example pointers

## Members

On a binding or a parameter of type `ptr S`, and on the name of an `alloc` of a struct:

- `p.x` pushes the value of the member `x`;
- `addrof p.x` pushes its address, to write it with `.`;
- `p.next.x` follows the members of type `ptr S` like `->` in C.

## The `,T` and `.T` words

`,T` reads a `T` at the address on top of the stack, and `.T` writes one. `,T.member` and `.T.member` only read or write that member, through nested structs and the elements of arrays if needed, `,Grid.cells.items.2`; `T` is a struct or a union. The address must be a `ptr T` or a `ptr`. These words are shorthands for `,` and `.` on a `ptr` of the type read or written, so they use the [operators](operators) that a program defines. A word defined by the program with the same name wins.

@example accessors

## Parameters

A parameter pushes its value. `addrof` on a parameter copies it in the frame, and the parameter is then read from the copy. When the type of a parameter has a user defined `.` operator, the copy is always made through it.
