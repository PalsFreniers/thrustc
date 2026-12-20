# os

`addin "std/os"` reaches the program and what surrounds it. Its words are in `std::os`, and those that can fail give a `Result` with a [`std::sys::Error`](library/sys).

@example os

## The process

| Word | Stack | Effect |
| --- | --- | --- |
| `os::exit` | `int code ->` | Stops the program with the status `code`, after the functions of `#pragma atexit`, which write the buffer of the standard output. The system keeps the 8 low bits of `code`. |
| `os::pid` | `-> int` | The number of the process. |
| `os::current_dir` | `ptr str::String target -> Result[bool,Error]` | Adds the path of the current directory to `target`. |
| `os::set_current_dir` | `str path -> Result[bool,Error]` | Changes the current directory, where the paths without a `/` at their start begin. |
| `os::random` | `array uint8 buffer -> Result[bool,Error]` | Fills `buffer` with random bytes of the system, good for keys and passwords. |

## The environment

`#e` is the list of the variables, as `NAME=value`, see [crt](library/crt). These words read it and change it:

| Word | Stack | Effect |
| --- | --- | --- |
| `os::env` | `str name -> Option[str]` | The value of a variable. |
| `os::set_env` | `str name str value -> Result[bool,Error]` | Gives a variable a value. |
| `os::unset_env` | `str name -> Result[bool,Error]` | Removes a variable: `true` when it was there. |

The strings that `os::env` and `#e` give are valid until the environment changes. A name that is empty or has a `=`, and a zero byte in a name or a value, are the error `INVALID_ARGUMENT`; `os::env` gives `none` for such a name. The changes are for this program and those that it starts, not for the one that started it. The C functions such as `getenv` do not see them.

## The arguments

`#v` is the list of the arguments, see [crt](library/crt). `os::args` reads them one by one and recognises the options:

```thrust
addin "std/io"
addin "std/os"
use std

// Takes `-v` or `--verbose`, `-o` or `--output` with a file, and files.
fn main -> int as
  os::args let os::Args all in
    true during go
      addrof all :next let option::Option[os::Arg] found in
        if found.present go
          found.value let os::Arg a in
            if "v" "verbose" a :is go
              "verbose" :println
            else if "o" "output" a :is go
              addrof all :value let option::Option[str] file in
                if file.present ! go "a file must follow --output" :eprintln 2 os::exit end
                "output " :print file.value :println
              end
            else if a.kind os::ArgKind::PLAIN = go
              "file " :print a.text :println
            else
              "unknown argument: " :eprint a.text :eprintln 2 os::exit
            end end end
          end
        end
        found.present
      end
    end
  end
  0
end
```

| Word | Stack | Effect |
| --- | --- | --- |
| `os::args` | `-> os::Args` | The arguments of the program, without its name. |
| `os::Args:next` | `ptr os::Args -> Option[os::Arg]` | The next argument, `none` at the end. |
| `os::Args:value` | `ptr os::Args -> Option[str]` | The value of the option that `:next` has just given, `none` when nothing follows it. |
| `os::Arg:is` | `str short str long os::Arg -> bool` | Whether the argument is the option `-short` or `--long`; an empty name is none. |

A `os::Arg` has a `text` and a `kind`, a `os::ArgKind`:

| Kind | Arguments | Text |
| --- | --- | --- |
| `SHORT` | `-v`; `-abc` is `-a`, `-b` then `-c`. | `v` |
| `LONG` | `--verbose` | `verbose` |
| `PLAIN` | The others, `-` alone, and all that follows `--`. | The whole argument. |
| `UNEXPECTED` | The value of `--verbose=value`, when the program has not taken it with `:value`. | `value` |

The value of an option is in its own argument, `--output=file` and `-ofile`, or is the next argument, whatever it is: in `--output -v`, the value is `-v`. Only the program knows which options take a value: it calls `:value` for them, before the next `:next`. It writes the errors and the help.

## Starting programs

@example command

`os::command` gives a `os::Command`, whose texts are copied. No shell reads them: an argument with a space or a `*` arrives as it is.

| Word | Stack | Effect |
| --- | --- | --- |
| `os::command` | `str program -> os::Command` | The program to start. Without a `/` in its name, it is looked for in the folders of the variable `PATH`. |
| `:arg` | `str text ptr os::Command ->` | Adds an argument. |
| `:dir` | `str path ptr os::Command ->` | Runs the program in another directory. A name such as `./tool` is then looked for there. |
| `:run` | `ptr os::Command -> Result[os::Status,Error]` | Starts the program and waits for its end. |
| `:capture` | `ptr str::String output ptr str::String errors ptr os::Command -> Result[os::Status,Error]` | The same, and adds what the program writes to its standard output and to its standard error to the two strings. |
| `:spawn` | `ptr os::Command -> Result[os::Process,Error]` | Starts the program without waiting. |
| `os::Process:wait` | `os::Process -> Result[os::Status,Error]` | Waits for the end of the program, once. |
| `os::Command:free` | `ptr os::Command ->` | Gives the memory of the command back. A command can start several times before. |

The program has the standard input, output and error of this one, its current directory, and its environment with the changes of `os::set_env`. What this one wrote is still in its buffer: call `io::flush` before, so that it comes first. The other files that this program opened with [fs](library/fs) are not given.

A `os::Status` has two `int`, and `:success` is `true` when `code` is 0:

| Member | Value |
| --- | --- |
| `code` | The status of the program, from 0 to 255, or 128 and the signal when a signal stopped it, as in a shell. |
| `signal` | The signal that stopped it, else 0. |

A program that does not start is an error, not a status: `NOT_FOUND` when it or its directory does not exist, `PERMISSION_DENIED` when it cannot be run, `INVALID_ARGUMENT` when a text has a zero byte. A script needs a first line such as `#!/bin/sh`.
