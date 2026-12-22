# Command line

```text
thrust [OPTIONS] compile [COMPILE OPTIONS] <file> [PROGRAM ARGUMENTS]
thrust [OPTIONS] run [COMPILE OPTIONS] <file> [PROGRAM ARGUMENTS]
thrust [OPTIONS] build [--release] [-s] [target]
thrust [OPTIONS] run [--release] [-s] [target] [-- PROGRAM ARGUMENTS]
thrust clean [-s]
thrust update [-s] [dependency]
thrust fetch [-s]
thrust [OPTIONS] test [--release] [-s] [filter]
thrust new [lib|exe] [--no-git] [-s] <name>
thrust init [lib|exe] [--no-git] [-s]
thrust --target-list
thrust --explain <code>
thrust [OPTIONS] --lsp [-e <entry>] [--target <target>] [--unsafe-arrays] [--freestanding]
thrust help
```

`compile` compiles the file, and `run` also runs the program once it is built, as `compile -r`. `-c` is another name for `compile`. `build`, `run` without a file, `clean`, `update`, `fetch` and `test` work on a project, which `new` and `init` create, see [Projects](projects). The compile options come **before** the file: everything after the file is given to the program when it runs.

## Global options

| Option | Effect |
| --- | --- |
| `-I <path>` | Adds a directory where `addin` looks for files. After them, `addin` looks in the standard library: `lib` next to the compiler, then `/usr/lib/thrust`, then `~/.local/lib/thrust`. |
| `-D<name>` | Defines a name for `#ifdef` and `#ifndef`. |
| `-E <limit>` | Limits the expansions of macros and includes (default 1000). |
| `-debug` | Adds debug information, with the values of the bindings. |
| `--target-list` | Prints the available targets. |
| `--error-limit <n>` | Stops after `n` errors (default 20), `0` for no limit. |
| `--explain <code>` | Prints the explanation of an error or a warning, such as `E0101`. |
| `--lsp` | Runs the language server, see [Language server](cli#language-server). |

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
| `--freestanding` | Leaves out `std/crt`, the start of the program: the program defines its own, see [crt](library/crt). |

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

## Language server

`thrust --lsp` is a language server: an editor starts it and talks to it on its standard input and output, with the Language Server Protocol. It offers:

- **diagnostics**: at every change, the server compiles the program from the text of the editor, saved or not, without building it, and shows the errors and warnings of each file with their codes. A file without `main` can be a part of a program: the missing `main` is not reported for it;
- **go to definition**, for every name: functions, macros, constants, types, bindings, members, enumerators; on the path of an `addin`, it opens the file;
- **hover**: the declaration of the name as the compiler sees it, with its stack effect, value, type or size, and the comment right above the declaration, see [Syntax](syntax#comments); on `:method`, the method that the type on the stack chooses, of a struct or of a model;
- **completion**: the names visible at the cursor, the keywords and the intrinsics, the members after `name.` and the enumerators after `Enum::`; after `:`, the methods that the value on top of the stack can call: those of its type with the same receiver, a value or a `ptr`, those of its model, or those of `va_list`; all the methods, each name once with the types that have it, when that type is not known, after an error before the cursor in the function; in the path of an `addin`, the files and directories where it is searched and the dependencies of the project.

In a project, a file is checked with the settings of the target whose root file is in the closest directory above it, a file of `tests/` as `thrust test` builds it, and the others with the directories of every target; the dependencies of the project are found too, see [Projects](projects). The server does not use the network: a git dependency that is not cloned yet is shown on `project.phrt`, and `thrust fetch` clones it. In `project.phrt`, the server shows its errors and completes its blocks and settings; while it has an error, the files are checked as if there were no project.

The global options, and `-e`, `--target`, `--unsafe-arrays` and `--freestanding` of `compile`, written after `--lsp`, apply to the compilations of the server: `thrust --lsp -I lib --target linux-x64`.

The directory `editors` of the repository holds what the editors need.

### Vim

`editors/vim` is a plugin for `.thrt` files, and for `.phrt` files whose blocks and settings it highlights too: highlighting, indentation of the blocks, `//` and `/* */` comments for `gq` and comment plugins, and `%` between a block word, its `elif`/`else` and its `end` with matchit. It has no language client. In the `.vimrc`:

```vim
set runtimepath+=/path/to/thrust/editors/vim
packadd! matchit
filetype plugin indent on
syntax on
```

### Neovim

The Vim plugin works in Neovim too. Neovim 0.11 starts the server with:

```lua
vim.lsp.config('thrust', { cmd = { 'thrust', '--lsp' }, filetypes = { 'thrust' }, root_markers = { '.git' } })
vim.lsp.enable('thrust')
```

### Helix

Helix has no grammar for thrust, so there is no highlighting. In `languages.toml`:

```toml
[language-server.thrust]
command = "thrust"
args = ["--lsp"]

[[language]]
name = "thrust"
scope = "source.thrust"
file-types = ["thrt"]
roots = []
comment-token = "//"
block-comment-tokens = { start = "/*", end = "*/" }
language-servers = ["thrust"]
```

### Visual Studio Code

`editors/vscode` is an extension with highlighting and the language client, for `.thrt` files and for `.phrt` files, the language `thrust project`, whose blocks and settings it highlights too. The settings `thrust.path` and `thrust.arguments` give the compiler and the options after `--lsp`. To build it and install it:

```sh
cd editors/vscode
npm install
npm run package
code --install-extension thrust-0.1.0.vsix
```

## Targets

The names have the form `<system>-<architecture>`, for example `linux-x64`, `linux-aarch64`, `macos-aarch64`, `windows-x64`, `wasm32` or `elf-riscv32` for bare metal. `thrust --target-list` gives the complete list. `int`, `uint` and pointers have the size of the word of the target: 8 bytes on 64 bits targets, 4 bytes on 32 bits ones.

The system calls `call0` … `call6` only exist on Linux targets. On other targets a program talks to the system through `extern` functions.

`elf-avr` is lightly optimized at `-O0`, because LLVM cannot build calls through a pointer for it otherwise. `mcu-x86` is refused: c3c cannot build for it, `elf-x86` is the closest target.

## Libraries

With `-static` or `-shared`, thrust builds a library with the C ABI and no entry point. Its functions are exported under their name, which `#pragma export` and `#pragma internal` change, see [Preprocessor](preprocessor). The functions of the standard library are weak in a library: the program that links it, or another library, has the same ones, and the linker keeps one copy.
