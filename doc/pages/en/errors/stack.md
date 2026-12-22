# Stack and types

The errors of the values on the stack and of their types, see [The stack](stack), [Control flow](control-flow) and [Types](types).

## E0401: not enough values

A word takes its arguments from the top of the stack: intrinsics, functions, `let` and `peek`, members and `funcall`. The stack has fewer values than the word takes. Each function starts with an empty stack, its parameters are bound to names.

```thrust
fn main -> int as 1 + end
```

Push the missing values before the word:

```thrust
fn main -> int as 1 2 + end
```

## E0402: invalid operand types

The operator does not accept these types. Arithmetic takes numbers, comparisons take values of compatible types, `&` and `|` take integers or bools.

```thrust
fn main -> int as 1 true + end
```

Use values of the types that the operator takes:

```thrust
fn main -> int as 1 2 + end
```

## E0403: loop that changes the stack

The body of `during` runs any number of times, so the stack must have the same types at the start of each iteration. The notes show the stack at the start of the loop and after one iteration.

```thrust
fn main -> int as during true go 1 end 0 end
```

Drop or store the values that an iteration pushes, and keep the counters of the loop in the same place:

```thrust
fn main -> int as 0 during dup 10 < go 1 + end end
```

## E0404: branches that leave different stacks

After an `if`, the code continues with the stack of the branch that ran, so every branch must leave the same types. An `if` without `else` must leave the stack as it found it. The notes show the stack on both paths.

```thrust
fn pick bool c -> int as if c go 1 end end
fn main -> int as 0 end
```

Give every branch the same result:

```thrust
fn pick bool c -> int as if c go 1 else 2 end end
fn main -> int as true pick end
```

## E0405: argument of the wrong type

The value on the stack cannot become the type of the parameter. An integer widens to a larger integer, and a known value converts when it fits; other conversions need a cast.

```thrust
fn half int x -> int as x 2 / end
fn main -> int as true half end
```

Pass a value of the right type, or cast it if the conversion is wanted:

```thrust
fn half int x -> int as x 2 / end
fn main -> int as 10 half end
```

## E0406: wrong results at the end of a function

At `end` and at `ret`, the stack must hold exactly the results of the signature. The notes show where the values on the stack come from.

```thrust
fn main -> int as 1 2 end
```

Drop the values that are not results, with `_`:

```thrust
fn main -> int as 1 2 _ end
```

## E0407: invalid cast

A cast converts one value between integers, bools, pointers and floats. A cast to a struct takes the values of its members, in their order, and `flatout` gives them back. A float only converts to and from numbers.

```thrust
fn main -> int as true @float64 _ 0 end
```

Convert through a type that the cast accepts:

```thrust
fn main -> int as 1 @float64 _ 0 end
```

## E0408: value that does not fit a binding

A typed binding accepts the values that convert to its type without a cast. The note shows where the value comes from.

```thrust
fn main -> int as true let int flag in end 0 end
```

Bind the value with its type, or with `any` to keep the type of the stack:

```thrust
fn main -> int as true let bool flag in end 0 end
```

## E0409: float used as an integer

The memory words `.8` to `.64` and the other words that work on raw integers do not accept floats.

```thrust
alloc any cell 8 end
fn main -> int as 1.5 cell .64 0 end
```

Convert the float with a cast:

```thrust
alloc any cell 8 end
fn main -> int as 1.5 @int cell .64 0 end
```

## E0410: deferred code changes the stack

The code of a `defer` starts from an empty stack, whatever its block holds, and must leave it empty.

```thrust
fn main -> int as
  defer 1 end
  0
end
```

Drop or store what it pushes:

```thrust
fn main -> int as
  defer 1 _ end
  0
end
```

## E0411: unknown method

`:name` calls a method of the type on top of the stack, which has none of that name.

```thrust
struct Point int x int y end
alloc Point p end
fn main -> int as p , :norm end
```

Declare the method of the type:

```thrust
struct Point int x int y end
fn Point:norm Point self -> int as self.x self.y + end
alloc Point p end
fn main -> int as p , :norm end
```

## E0412: receiver of the wrong kind

A method takes its receiver as a value or as a pointer, and the top of the stack must be the same: the compiler does not read or store it for the call.

```thrust
struct Point int x int y end
fn Point:norm Point self -> int as self.x self.y + end
alloc Point p end
fn main -> int as p :norm end
```

Read the value with `,`, or declare the receiver `ptr Point`:

```thrust
struct Point int x int y end
fn Point:norm Point self -> int as self.x self.y + end
alloc Point p end
fn main -> int as p , :norm end
```

## E0413: not an Option or a Result

`try` and `unwrap` take an `std::option::Option` or a `std::result::Result` of `addin "std/option"` on top of the stack.

```thrust
addin "std/option"
use std
fn main -> int as 5 unwrap end
```

Make one with `std::option::some[T]`, `std::option::none[T]`, `std::result::ok[T,E]` or `std::result::err[T,E]`:

```thrust
addin "std/option"
use std
fn main -> int as 5 option::some[int] unwrap end
```

## E0414: `try` in a function that cannot return the failure

`try` returns the failure: the function must return only an `std::option::Option` for an `Option`, or only a `std::result::Result` with the same error type for a `Result`.

```thrust
addin "std/option"
use std
fn first -> int as 5 option::some[int] try end
fn main -> int as first end
```

Return an `Option`, or stop on a failure with `unwrap`:

```thrust
addin "std/option"
use std
fn first -> int as 5 option::some[int] unwrap end
fn main -> int as first end
```

## E0416: a method of `va_list` with or without a type

`:get` and `:is` of a `va_list` take the type of the value between brackets; `:len`, `:type` and `:type_name` take none, and the methods of the other types neither.

```thrust
fn main -> int as va_init 5 end let va_list args in 0 args :get _ end 0 end
```

Write the type that the value has:

```thrust
fn main -> int as va_init 5 end let va_list args in 0 args :get[int] _ end 0 end
```

## E0417: `va_rebind` on a target that it does not know

`va_rebind` makes the `va_list` of C of Linux, the BSD, Android and the targets without a system on x86, x64, aarch64 and riscv, and of macOS on x64. The systems of Apple on aarch64 and Windows have other ones.

```thrust
// thrust --target macos-aarch64
fn main -> int as va_init 1 end va_rebind _ 0 end
```

There, give the values to a function written in thrust, which takes the `va_list`:

```thrust
// thrust --target macos-aarch64
fn count va_list args -> int as args :len @int end
fn main -> int as va_init 1 end count _ 0 end
```

## E0418: `va_rebind` without `std/crt`

`va_rebind` calls `std::crt::c_va_list`, which `std/crt` gives to the programs that have a system. Without a system, or with `--freestanding`, the program includes it itself.

```thrust
// thrust --target elf-x64
fn main -> int as va_init 1 end va_rebind _ 0 end
```

Include `std/crt/rebind`:

```thrust
// thrust --target elf-x64
addin "std/crt/rebind"
fn main -> int as va_init 1 end va_rebind _ 0 end
```

## E0419: `flatout` on a value that is no struct

`flatout` replaces a struct, a `str` or an `array` by its members. The other values have none, a union has no fixed member, and those of a value of a model are its own.

```thrust
fn main -> int as 5 flatout _ 0 end
```

Use it on a struct:

```thrust
struct Point int x int y end
fn main -> int as 3 4 @Point flatout _ _ 0 end
```

## E0420: struct used as an integer

The memory words `.8` to `.64` and the system calls take integers and addresses. A struct, a `str` included, is one value of several members.

```thrust
alloc any cell 8 end
fn main -> int as "hello" cell .64 0 end
```

Replace it by its members with `flatout`, here to keep the length:

```thrust
alloc any cell 8 end
fn main -> int as "hello" flatout _ cell .64 0 end
```
