# Command line

```text
thrust [OPTIONS] -c [COMPILE OPTIONS] <file> [PROGRAM ARGUMENTS]
thrust --target-list
thrust --explain <code>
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
| `--error-limit <n>` | Stops after `n` errors (default 20), `0` for no limit. |
| `--explain <code>` | Prints the explanation of an error or a warning, such as `E0101`. |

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

## Errors and warnings

The compiler reports every problem it finds, in this form:

```text
[ERROR E0404] pick.thrt:1:40 => the stack differs between the branches that join here
    1 | fn pick bool c -> int as if c go 1 end end
      |                                        ^~~
[NOTE] pick.thrt:1:40 => on the other path: nothing
[NOTE] pick.thrt:1:40 => on this path: int
[HELP] every branch must leave the same types on the stack, and an `if` without `else` must leave it unchanged
aborting due to 1 previous error
For more information about this error, try `thrust --explain E0404`.
```

- The label gives the severity and the code: `[ERROR E0404]`, `[WARNING W0102]`. Then come the file, the line and the column, from 1, and the message.
- The line of the code follows, with the word marked by `^~~`.
- `[NOTE]` points at a place that explains the problem, `[HELP]` suggests a fix. They belong to the error above them.
- An error stops the build: no executable is written and the exit status is 1. A warning lets the build go on.
- After an error, the compiler skips to the next function or declaration and goes on, to report the other errors. It stops after `--error-limit` errors, 20 by default.
- The diagnostics are ordered by file, in the order the files were read, then by position. The last line counts them, then points to `--explain` for their codes.
- Colors are used when the output is a terminal and the variable `NO_COLOR` is not set: red errors, yellow warnings, cyan notes and green helps.

The codes are explained in [Errors](errors), and by `thrust --explain <code>`.

## Targets

The names have the form `<system>-<architecture>`, for example `linux-x64`, `linux-aarch64`, `macos-aarch64`, `windows-x64`, `wasm32` or `elf-riscv32` for bare metal. `thrust --target-list` gives the complete list. `int`, `uint` and pointers have the size of the word of the target: 8 bytes on 64 bits targets, 4 bytes on 32 bits ones.

The system calls `call0` … `call6` only exist on Linux targets. On other targets a program talks to the system through `extern` functions.

## Libraries

With `-static` or `-shared`, thrust builds a library with the C ABI and no entry point. Its functions are exported under their name, which `#pragma export` and `#pragma internal` change, see [Preprocessor](preprocessor).
