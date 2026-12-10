# Command line

```text
thrust [OPTIONS] -c [COMPILE OPTIONS] <file> [PROGRAM ARGUMENTS]
thrust --target-list
thrust help
```

The options of `-c` come **before** the file: everything after the file is given to the program when `-r` runs it.

## Global options

| Option | Effect |
| --- | --- |
| `-I <path>` | Adds a directory where `addin` looks for files. |
| `-D<name>` | Defines a name for `#ifdef` and `#ifndef`. |
| `-E <limit>` | Limits the expansions of macros and includes (default 1000). |
| `-debug` | Adds debug information, with the values of the bindings. |
| `--target-list` | Prints the available targets. |

## Compile options

| Option | Effect |
| --- | --- |
| `-r` | Runs the program after compiling it. |
| `-o <file or dir>` | Where to write the executable. By default, next to the source, without `.thrt`. |
| `-s` | Silent: does not print the steps of the compilation. |
| `-e <name>` | Uses another entry function than `main`. |
| `--target <target>` | Compiles for another target. |
| `-O0` … `-O5` | Optimisation level, `-O0` by default. |
| `-Osize`, `-Oz` | Optimises for size, `-Oz` for the smallest code. |
| `-Ofast` | The highest level, the same as `-O5`. |
| `-static`, `-shared` | Builds a static or a shared library instead of an executable. |
| `-z <arg>` | Gives an extra argument to the linker. |
| `-cf` | Writes the control flow graph in the dot format, and converts it to SVG with Graphviz `dot`. |
| `--unsafe-arrays` | Removes the bounds checks of arrays at run time, see [Structs, unions and arrays](aggregates). |

## Targets

The names have the form `<system>-<architecture>`, for example `linux-x64`, `linux-aarch64`, `macos-aarch64`, `windows-x64`, `wasm32` or `elf-riscv32` for bare metal. `thrust --target-list` gives the complete list. `int`, `uint` and pointers have the size of the word of the target: 8 bytes on 64 bits targets, 4 bytes on 32 bits ones.

The system calls `call0` … `call6` only exist on Linux targets. On other targets a program talks to the system through `extern` functions.

## Libraries

With `-static` or `-shared`, thrust builds a library with the C ABI and no entry point. Its functions are exported under their name, which `#pragma export` and `#pragma internal` change, see [Preprocessor](preprocessor).
