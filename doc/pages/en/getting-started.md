# Getting started

## Requirements

- **c3c**, the C3 compiler, version 0.8.6 or later, in your `PATH`. thrust is written in C3 and uses `c3c` to compile the LLVM IR that it produces, so it is needed both to build thrust and to compile thrust programs.
- **Linux** to run the examples as they are: they write to the standard output with Linux system calls.

## Building the compiler

From the root of the project:

```text
c3c build
```

The compiler is `build/thrust`. `c3c test` runs its test suite, including every example of this documentation.

## A first program

Save this program as `hello.thrt`:

@example hello

Compile it and run it:

```text
thrust run hello.thrt
```

`run` compiles the file and runs the program once it is built (`compile` only compiles it). The executable is written next to the source, as `hello`, together with the LLVM IR in `hello.ll`.

## How a program is organised

- `addin "std/io"` includes the input and the output of the [standard library](library), and `use std` lets the program write `io::…` for `std::io::…`.
- `fn main -> int as … end` is the entry point. It takes nothing and leaves one `int` on the stack, the exit code of the program.
- `"Hello, thrust!\n"` pushes a string, and its method `:print` writes it on the standard output.
- `0` is the exit code.

The [next page](cli) lists the options of the compiler.
