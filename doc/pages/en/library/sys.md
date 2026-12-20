# sys

`addin "std/sys"` reaches the system. It has two levels:

- `std::sys::linux`, in `std/sys/linux`, makes the system calls of Linux and gives what the kernel gives: a negative number is an error, `-errno`;
- `std::sys`, in `std/sys/calls`, makes the same calls and gives a `std::result::Result` with a `std::sys::Error`, see [Option and Result](options).

The data comes first and the file descriptor last, on top of the stack:

@example system_calls

| Word | Stack | Effect |
| --- | --- | --- |
| `std::sys::read` | `array uint8 buffer int fd -> Result[uint,Error]` | Reads at most `buffer.len` bytes of `fd`: the number read, 0 at the end. |
| `std::sys::write` | `str data int fd -> Result[uint,Error]` | Writes the bytes of `data` to `fd`: the number written. |
| `std::sys::exit` | `int code ->` | Stops the program with the status `code`, without the functions of `#pragma atexit`. |
| `std::sys::mmap` | `ptr address uint size int protection int flags int fd int file_offset -> Result[ptr,Error]` | Maps memory, as `mmap` in C. |
| `std::sys::munmap` | `ptr address uint size -> Result[bool,Error]` | Unmaps memory. |
| `std::sys::linux::read` | `ptr data uint len int fd -> int` | The raw call. |
| `std::sys::linux::write` | `ptr data uint len int fd -> int` | The raw call. |
| `std::sys::linux::ioctl` | `int fd uint request ptr argument -> int` | The raw call. |
| `std::sys::linux::getrandom` | `ptr data uint len uint flags -> int` | The raw call, `getrandom` in C: the number of bytes written. |
| `std::sys::linux::clock_gettime` | `int clock ptr time -> int` | Writes the time of `clock` to `time`: its seconds, then its nanoseconds, two `int64` on every architecture. |
| `std::sys::linux::exit` | `int code ->` | The raw call, `exit_group`. |
| `std::sys::linux::mmap` | `ptr address uint size int protection int flags int fd int file_offset -> int` | The raw call. |
| `std::sys::linux::munmap` | `ptr address uint size -> int` | The raw call. |

## Errors

`std::sys::Error`, in `std/sys/error`, is an `enum int32` of the values of `errno` on Linux, under their POSIX names, such as `Error::ENOENT`. The most common ones also have a readable name with the same value: `NOT_PERMITTED`, `NOT_FOUND`, `INTERRUPTED`, `INPUT_OUTPUT`, `BAD_DESCRIPTOR`, `WOULD_BLOCK`, `OUT_OF_MEMORY`, `PERMISSION_DENIED`, `BUSY`, `ALREADY_EXISTS`, `CROSS_DEVICE`, `NOT_A_DIRECTORY`, `IS_A_DIRECTORY`, `INVALID_ARGUMENT`, `TOO_MANY_FILES`, `NO_SPACE`, `READ_ONLY`, `BROKEN_PIPE`, `NAME_TOO_LONG`, `UNSUPPORTED` (`ENOSYS`), `DIRECTORY_NOT_EMPTY`, `ADDRESS_IN_USE`, `CONNECTION_RESET`, `TIMED_OUT` and `CONNECTION_REFUSED`.

| Word | Stack | Effect |
| --- | --- | --- |
| `:name` | `Error -> str` | The POSIX name, such as `"ENOENT"`. |
| `:message` | `Error -> str` | The text of `strerror`, such as `"No such file or directory"`. |
