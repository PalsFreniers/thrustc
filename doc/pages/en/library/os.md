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
