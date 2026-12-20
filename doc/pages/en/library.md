# Standard library

The standard library comes with the compiler, in `lib`, and works on Linux for now. `addin` finds it without `-I`, see [Command line](cli). Its names are in the namespace `std`: after `use std`, `std::mem::new[Point]` is `mem::new[Point]`, see [Namespaces](namespaces).

A module is included whole, such as `addin "std/mem"`, or one file at a time, such as `addin "std/mem/arena"`; `addin "std"` includes them all.

| Module | Content |
| --- | --- |
| [crt](library/crt) | The start of the program, `#v` and `#e`; every executable has it. |
| [io](library/io) | `:print` and its kin, the buffer of the standard output, the lines of the standard input. |
| [fmt](library/fmt) | Integers, floats and strings written with a width, a base or a precision. |
| [fs](library/fs) | Files and directories: opened, read whole, written, copied, renamed, removed; the parts of a path. |
| [str](library/str) | Searching, cutting and comparing strings, the numbers in them, their UTF-8 characters, strings that grow. |
| [list](library/list) | `List[T]`, elements that grow: added, removed, searched, sorted. |
| [map](library/map) | `Map[K,V]`, values found by their keys. |
| [set](library/set) | `Set[T]`, elements that are there once: union, intersection, difference. |
| [hash](library/hash) | The hashes of the keys, and the method `:hash` of a type of the program. |
| [time](library/time) | Durations, the clocks of the system, dates in UTC and their text. |
| [os](library/os) | The exit, the current directory, random bytes, the environment, the options of the command line, starting programs. |
| [math](library/math) | Integers that check their results, their bits, floats, sines and logarithms, random numbers from a seed. |
| [sys](library/sys) | The calls of the system, raw or with their errors, and the errors of the system. |
| [mem](library/mem) | Dynamic memory: the heap and arenas. |
| [check](library/check) | Checks of a running program: a condition, two values, an option or a result; a failure stops it with its place. |
| [option](options) | `Option` and `Result`, for `try` and `unwrap`. |

`thrust test` adds `std/testing` to the files of `tests/`, see [Tests](tests).
