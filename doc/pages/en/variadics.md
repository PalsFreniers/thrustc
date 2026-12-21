# Variadic functions

A function takes any number of values of any types through a parameter of type `va_list`, which can be at any place among its parameters. The `va_list` keeps the type of each value, so the function asks for it before reading it.

@example variadics

## Making a va_list

```text
va_init <words> end
```

pushes a `va_list` of the values that the words leave above the stack where the block started. The block can take values from below it, as `x va_init dup end`, which puts a copy of `x` in the list. A struct, `str` included, is one value and must be whole above the start ([E0415](errors/stack)). `va_init end` is an empty list.

The values are copied into the frame of the function that runs `va_init`, as a local `alloc`: the `va_list` can be given to the functions it calls, but not returned nor kept after that function ends. A `va_init` in a loop uses the same memory at each iteration.

## Reading a va_list

`va_list` has six methods, built into the language. The index of a value is below the `va_list`, which is on top as for every method:

| Word | Stack | Effect |
| --- | --- | --- |
| `:len` | `va_list -> uint` | The number of values. |
| `:type` | `index va_list -> uint64` | The `typeid` of the value. |
| `:type_name` | `index va_list -> str` | The name of its type, such as `geo::Point`. |
| `:is[T]` | `index va_list -> bool` | Whether the value is a `T`. |
| `:get[T]` | `index va_list -> T` | The value, which must be a `T`. |
| `:as[M]` | `index va_list -> Option[M]` | The value as a value of the model `M` when its type satisfies it, else `none`, see [Models](models). |

The type between brackets is written without spaces, a pointer as `ptr(T)` (see [Generics](generics)). The index is checked: out of the values, the program stops as for an index out of an array. `:get` also checks the type: on Linux, when it differs, the program writes `<file>:<line>:<column>: value 0 of the va_list is a float64, not an int` on the standard error after the functions of `#pragma atexit`, and exits with the code 101. Without a system, both stop on an invalid instruction.

## typeid

`typeid <type>` pushes a `uint64` that names the type: the FNV-1a hash of its full name, such as `int`, `geo::Point`, `ptr int` or `Box[int]`. It is known while compiling, so `const` and `static_assert` can use it, and it is the same in every compilation: a library built apart reads the `va_list` of a program. An `alias` has the `typeid` of its type, a `type` has its own. `int64` is the same type as `int` on 64-bit targets, so its `typeid` is that of `int` there.

A `va_list` is a value of thrust, not the `va_list` of C: an `extern` function written in thrust takes it as it is.

## Cva_list

`va_rebind` takes a `va_list` and pushes a `Cva_list`, the `va_list` of C, for the functions of C that take one, such as `vprintf` or `vsnprintf`:

```thrust
extern vsnprintf ptr buffer uint size ptr format Cva_list args -> int32 end
```

The values are given as a C function reads them after `...` with `va_arg`: an integer of less than 32 bits or a `bool` becomes an `int` of C, a `float32` a `double`, and structs and unions go by value, or by their address where the C ABI of the target wants it (above 16 bytes on aarch64 and riscv64, above 8 on riscv32). A `Cva_list` is opaque, thrust does not read it. It lives as long as its `va_list`, and a C function uses it up: each `va_rebind` starts from the first value again, so write it once for each call.

`Cva_list` is only for the functions that do not come from the language: a function of thrust, `extern` ones included, takes the `va_list` itself, with the types of its values. `va_rebind` knows the `va_list` of C of Linux, the BSD, Android and the targets without a system on x86, x64, aarch64 and riscv, and of macOS on x64 ([E0417](errors/stack)). It calls `std::crt::c_va_list`, which `std/crt` gives to the programs with a system; without one, write `addin "std/crt/rebind"` ([E0418](errors/stack)).
