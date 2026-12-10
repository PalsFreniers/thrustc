# Projects

A project is a directory with a `project.thrt` file. It names the targets that the project builds: each one is compiled from a root file, which reaches the others with `addin`.

`thrust new demo` creates one, in the new directory `demo`; `thrust init` creates one in the current directory, named after it. Both make an executable whose `main` does nothing yet; `thrust new lib geo` makes a static library instead, with its names in `namespace geo` (`exe` is the default). They also start a git repository with a `.gitignore` for `build/`, when git is installed and the directory is not already in a repository; `--no-git` prevents it.

```text
demo/
  project.thrt
  src/main.thrt
  src/helper.thrt
```

```thrust
project "demo" version "0.1.0"
  include "vendor"
end

executable demo
  main "src/main.thrt"
  optimize 2
end

static_library shapes
  main "src/shapes.thrt"
end
```

`project.thrt` is read by the lexer and the preprocessor of the language: comments and `#if OS "linux" =` work in it, with the names of the host.

## Blocks

| Block | Effect |
| --- | --- |
| `project "<name>" … end` | The name of the project, its `version`, and the settings that every target starts from. |
| `executable <name> … end` | An executable. |
| `static_library <name> … end` | A static library, as `-static`. |
| `shared_library <name> … end` | A shared library, as `-shared`. |

## Settings

| Setting | Effect |
| --- | --- |
| `main "<path>"` | The root file, from the directory of the project. Every target has one. Its directory is searched by `addin`. |
| `entry <name>` | The entry function, as `-e`. |
| `optimize <level>` | The level of the release profile: `0` to `5`, `size`, `tiny` or `fast`. |
| `unsafe_arrays` | As `--unsafe-arrays`. |
| `define <name>` | As `-D<name>`. |
| `include "<path>"` | A directory for `addin`, as `-I`. |
| `link "<arg>"` | An argument of the linker, as `-z`. |
| `platform "<target>"` | Compiles for another target, as `--target`. |
| `output "<name>"` | The name of the output, the name of the target by default. |
| `version "<version>"` | The version of the project, in the `project` block only. |

A target takes the settings of the `project` block, then its own: the lists (`define`, `include`, `link`) add up, the others replace them.

## Commands

The commands look for `project.thrt` in the current directory, then in the directories above it.

| Command | Effect |
| --- | --- |
| `thrust build [target]` | Builds every target, in the order of the file, or only one. |
| `thrust run [target] [-- <args>]` | Builds the executable and runs it with the arguments after `--`. Without a name, the project must have only one executable. |
| `thrust clean` | Removes the `build` directory of the project. |

`-s` makes them silent. By default, the targets are built in the debug profile, into `build/debug`: without optimisation, with the debug information of `-debug`. `--release` builds them into `build/release`, at the level of `optimize`, `-O3` by default, without the debug information. The global options, such as `-I` and `-D`, apply too: `thrust -D TRACE build`.

`thrust run <file>` still compiles and runs a single file, see [Command line](cli).
