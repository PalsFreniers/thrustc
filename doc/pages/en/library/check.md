# check

`addin "std/check"` checks a running program. Its words are in `std::check`; each one takes a message last.

@example check

When a check fails, the program writes what is left of its standard output, then the place of the check, its message and the values it compared on the standard error, and stops with the code 102, after the functions of `#pragma atexit`:

```text
src/main.thrt:12:9: check failed: the total
  left: 5
  right: 6
```

The place is where the check is written, also in a generic or a macro: the compiler gives it with `#pragma caller_place`, see [the pragmas](preprocessor). The checks are the same in debug and in release. In a test, `assert` stops it the same way.

| Word | Stack | Fails when |
| --- | --- | --- |
| `check::that` | `bool condition str message ->` | `condition` is false. |
| `check::fail` | `str message ->` | Always: for a case that cannot happen. It does not return, so the branch where it is takes any stack. |
| `check::equal[T]`, `check::not_equal[T]` | `T left T right str message ->` | `left = right` is false, or true. |
| `check::less[T]`, `check::less_equal[T]` | `T left T right str message ->` | `left < right`, or `left <= right`, is false. |
| `check::greater[T]`, `check::greater_equal[T]` | `T left T right str message ->` | `left > right`, or `left >= right`, is false. |
| `check::near` | `float64 left float64 right float64 tolerance str message ->` | `left` and `right` are farther apart than `tolerance`, or one is NaN. |
| `check::some[T]` | `Option[T] value str message -> T` | `value` is `none`; else it gives the value. |
| `check::ok[T,E]` | `Result[T,E] value str message -> T` | `value` is an `err`, which it writes; else it gives the value. |

The comparisons need the operator on `T`, and `:eprint` to write the values: the integers, the floats, `str` and the structs that define them. A `bool` is checked with `check::that`: `a b ^ ! "same" check::that`. `check::ok` also needs `:eprint` on `E`, which `sys::Error` has.
