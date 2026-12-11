# Standard library

The standard library comes with the compiler, in `lib`, and works on Linux for now. `addin` finds it without `-I`, see [Command line](cli). Its names are in the namespace `std`: after `use std`, `std::mem::new[Point]` is `mem::new[Point]`, see [Namespaces](namespaces).

A module is included whole, such as `addin "std/mem"`, or one file at a time, such as `addin "std/mem/arena"`; `addin "std"` includes them all.

| Module | Content |
| --- | --- |
| [crt](library/crt) | The start of the program, `#v` and `#e`; every executable has it. |
| [io](library/io) | `:print` and its kin, the buffer of the standard output, the lines of the standard input. |
| [fmt](library/fmt) | Integers, floats and strings written with a width, a base or a precision. |
| [str](library/str) | Searching, cutting and comparing strings, the numbers in them, their UTF-8 characters, strings that grow. |
| [list](library/list) | `List[T]`, elements that grow: added, removed, searched, sorted. |
| [sys](library/sys) | The calls of the system, raw or with their errors, and the errors of the system. |
| [mem](library/mem) | Dynamic memory: the heap and arenas. |
| [option](options) | `Option` and `Result`, for `try` and `unwrap`. |

`thrust test` adds `std/testing` to the files of `tests/`, see [Tests](tests).
