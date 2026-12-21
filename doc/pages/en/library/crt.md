# crt

`std/crt` starts the program, as `crt1.o` and the C library start a C program. The compiler adds it to every executable, without `addin`: it reads the command line and the environment, runs the functions of `#pragma atinit`, calls the entry function, runs those of `#pragma atexit`, and stops the program with the result of the entry function.

@example command_line

| Word | Stack | Effect |
| --- | --- | --- |
| `#v` | `-> array str` | The arguments of the program, its name first, as `argv` in C. `#v.len` is their number. |
| `#e` | `-> array str` | The environment of the program, as `NAME=value`. |

The views of `#v` and `#e` point to the strings that the system gave to the program. In a library, `#v` and `#e` are those of the program that links it. A library linked by a C program fills them itself, before the functions of `#pragma atinit`, with the arguments that glibc, macOS and FreeBSD give to the functions of `.init_array`; with musl or on Windows, they stay empty.

On Linux, `std/crt` defines `_start`, in assembly for each architecture, and the views live on the stack of the start. On a system with a C library, such as macOS or Windows, it defines `main`, called by the C library, and the views live in memory of `malloc`. It also gives `memset`, `memcpy`, `memmove`, `memcmp` and `strlen` to the programs without a C library: LLVM calls them for the loops that it recognises. `va_rebind` calls its `std::crt::c_va_list`, also given to libraries, see [Variadic functions](variadics). On Linux, the compiler calls its `std::crt::index_out_of_bounds` and `std::crt::range_out_of_bounds` when an index of `at` or a bound of `view` is out of an array, see [Structs, unions and arrays](aggregates). On 32-bit targets, it gives `__udivdi3`, `__umoddi3`, `__divdi3` and `__moddi3`, which divide the 64-bit integers, and on `linux-riscv32` the functions that convert them to floats and back, such as `__floatdidf`.

## Freestanding

A target without a system, such as `elf-x64` or `wasm32`, has no start: the program, or the code that links it, defines its own. `--freestanding`, or the setting `freestanding` of a project, leaves `std/crt` out on the other targets too, for a program that defines its own `_start`. The compiler gives it these names:

| Name | Effect |
| --- | --- |
| `thrust::main` | Calls the entry function, and gives its result. |
| `thrust::init` | Runs the functions of `#pragma atinit`. |
| `thrust::fini` | Runs the functions of `#pragma atexit`. |
| `thrust::argv`, `thrust::envp` | The `array str` that `#v` and `#e` read; nothing fills them without `std/crt`. |

```thrust
// thrust compile --freestanding
addin "std/sys/linux"
use std

asm
  ".globl _start"
  "_start:"
  "  and rsp, -16"
  "  call begin"
end

#pragma export "begin"
fn begin as
  thrust::init
  thrust::main let int status in
    thrust::fini
    status sys::linux::exit
  end
end

fn main -> int as 0 end
```
