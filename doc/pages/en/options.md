# Option and Result

`addin "std/option"` gives two generic structs of the standard library, on Linux:

- `std::option::Option[T]`, a `T` that may be missing: `5 std::option::some[int]` holds a value, `std::option::none[int]` holds none;
- `std::result::Result[T,E]`, a `T` or the error `E` that prevented it: `5 std::result::ok[int,Error]` or `e std::result::err[int,Error]`.

Two words of the language take them on top of the stack:

- `try` gives the value, or returns the failure at once: the function returns a `none`, or an `err` with the same error, after its deferred code, as `ret` does. The function returns only an `std::option::Option` for an `Option`, and only a `std::result::Result` with the same error type `E` for a `Result`;
- `unwrap` gives the value, or stops the program: it writes `<file>:<line>:<column>: unwrap on a none` (or `on an err`) on the standard error and exits with the code 101, after the functions of `#pragma atexit`, so what the program wrote comes first.

@example options

| Word | Stack | Effect |
| --- | --- | --- |
| `std::option::some[T]` | `T -> Option[T]` | A value. |
| `std::option::none[T]` | `-> Option[T]` | No value. |
| `:is_some`, `:is_none` | `Option[T] -> bool` | Whether it holds a value. |
| `:or` | `T Option[T] -> T` | The value, or the one below. |
| `std::result::ok[T,E]` | `T -> Result[T,E]` | A value. |
| `std::result::err[T,E]` | `E -> Result[T,E]` | An error. |
| `:is_ok`, `:is_err` | `Result[T,E] -> bool` | Whether it holds a value. |
| `:or` | `T Result[T,E] -> T` | The value, or the one below. |
| `:error` | `Result[T,E] -> E` | The error; stops the program for an `ok`. |
| `:ok` | `Result[T,E] -> Option[T]` | The value, without the error. |

The methods are those of [Methods](methods): `x :is_some` takes the struct itself, read with `,` from a pointer.
