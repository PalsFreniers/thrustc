# io

`addin "std/io"` gives the input and the output of the program, on Linux. The built-in types have the methods `:print`, `:println`, `:eprint` and `:eprintln`: `:print` writes the value to the standard output, `:eprint` to the standard error, and `ln` adds a new line. A `sys::Error` has them too, and writes its message.

@example input_output

| Type | Written as |
| --- | --- |
| `int`, `int8` … `int64`, `uint`, `uint8` … `uint64` | In decimal, `-` before a negative value; a `uint8` is a number. |
| `float32`, `float64` | With 6 decimals, as [`fmt::float`](library/fmt). |
| `bool` | `true` or `false`. |
| `str` | Its bytes. |
| `ptr` | In hexadecimal, `0xff`; `null` is `(null)`. |

The standard output goes through a buffer of 4 KiB, as in C: on a terminal it goes to the system at each line, else when the buffer is full. It also goes when the program ends, as a function of `#pragma atexit` of priority 0, after the other ones, and it is ready before the functions of `#pragma atinit`, and with `std::io::flush`. The standard error has no buffer.

A write that fails does not stop the program: its bytes are lost, and the writer keeps the first error for the next flush.

| Word | Stack | Effect |
| --- | --- | --- |
| `std::io::printf` | `str text va_list args ->` | Writes `text` to the standard output, its holes `{}` filled with the values of `args`, as [`fmt::format`](library/fmt) does, whatever its length; with `addin "std/io/printf"`, which brings `std/fmt/format`. |
| `std::io::eprintf` | `str text va_list args ->` | The same to the standard error. |
| `std::io::flush` | `-> Result[bool,std::sys::Error]` | Gives the buffer of the standard output to the system: the first error since the last flush. |
| `std::io::read` | `array uint8 buffer -> Result[uint,std::sys::Error]` | Reads at most `buffer.len` bytes of the standard input: the number of bytes read, 0 at the end. |
| `std::io::read_line` | `array uint8 buffer -> Result[uint,std::sys::Error]` | Reads a line with its `\n`: the number of bytes read, 0 at the end. A line longer than `buffer` gives what fits, without `\n`, and the next call gives the rest. |
| `std::io::read_line_to` | `ptr std::str::String line -> Result[uint,std::sys::Error]` | Adds a whole line with its `\n` to `line`, which grows: the number of bytes read, 0 at the end. |

`io::read`, `io::read_line` and `io::read_line_to` share the buffer of `io::stdin`, a reader, so they can be mixed. An empty line gives 1, its `\n`, and only the end of the input gives 0:

```thrust
addin "std/io"
use std

alloc uint8 line 64 end

// Each line of the standard input, numbered.
fn main -> int as
  1 true during go
    0 @uint line io::read_line :or let int number uint n in
      if n 0 @uint > go
        number :print ": " :print n line.data let str text in text :print end
      end
      number 1 + n 0 @uint >
    end
  end _
  0
end
```

## Writers

A `std::io::Writer` is a file descriptor with a buffer of 4 KiB. `std::io::stdout` and `std::io::stderr` are the writers of the standard output and the standard error.

| Word | Stack | Effect |
| --- | --- | --- |
| `std::io::Writer:init` | `int fd ptr Writer ->` | Gives the writer the file descriptor `fd`, an empty buffer and no error. |
| `std::io::Writer:write` | `str text ptr Writer ->` | Writes the bytes of `text`. |
| `std::io::Writer:flush` | `ptr Writer -> Result[bool,std::sys::Error]` | Gives the buffer to the system: the first error since the last flush, which it forgets. |

## Readers

A `std::io::Reader` is a file descriptor with a buffer of 4 KiB. `std::io::stdin` is the reader of the standard input. A reader takes from the system more than it gives, so a file descriptor is read through one reader.

| Word | Stack | Effect |
| --- | --- | --- |
| `std::io::Reader:init` | `int fd ptr Reader ->` | Gives the reader the file descriptor `fd` and an empty buffer. |
| `std::io::Reader:read` | `array uint8 buffer ptr Reader -> Result[uint,std::sys::Error]` | As `io::read`. |
| `std::io::Reader:read_line` | `array uint8 buffer ptr Reader -> Result[uint,std::sys::Error]` | As `io::read_line`. |
| `std::io::Reader:read_line_to` | `ptr std::str::String line ptr Reader -> Result[uint,std::sys::Error]` | As `io::read_line_to`. |
