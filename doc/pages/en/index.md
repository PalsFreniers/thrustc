# thrust

thrust is a compiled, statically typed, stack-based language in the family of Forth and Porth. A program is a sequence of words separated by spaces: values are pushed on a stack, and words take their arguments from it and push their results back. The compiler checks the types of every cell of the stack, then produces LLVM IR and a native executable.

@example first_program

## What thrust gives you

- **A typed stack**: fixed width integers, floats, booleans, typed pointers, strings, structs, unions, arrays, enums and function pointers, with checked conversions.
- **No runtime**: programs are freestanding, the C library is never linked unless you ask for it.
- **Many targets**: Linux, the BSDs, macOS, Windows, WebAssembly and bare metal, through LLVM.
- **Compile time evaluation**: constants, `static_assert`, a preprocessor and type queries.
- **User defined operators**, including how values are read and written through pointers.

## Reading this documentation

The [Getting started](getting-started) page installs the compiler and runs a first program. The pages that follow form the reference of the language, in the order of the sidebar. Every example of this documentation is compiled and run by the test suite of the compiler, and the output shown under it is the output of the program.

> The examples print their results with a few helpers, `puts`, `print` and `print_uint`, from the file `doc/examples/lib/io.thrt`. They are not part of the language: thrust has no standard library yet.
