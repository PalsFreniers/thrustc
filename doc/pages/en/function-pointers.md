# Function pointers

## Types

```text
fn <types> [-> <types>] end
```

is the type of a pointer to a function, for example `fn int int -> int end` or `fn end`. It is one cell, the size of a pointer. Two function types with the same cells are the same type, unless one is made with `type`.

## Taking and calling

`addrof <function>` pushes the address of a function, external functions included. `funcall` calls the function whose address is on top of the stack, with the arguments below it, and pushes its results.

@example function_pointers

Function pointers of the same type compare. There is no arithmetic on them, and `@ptr` or a cast to an alias converts them to and from `ptr`.
