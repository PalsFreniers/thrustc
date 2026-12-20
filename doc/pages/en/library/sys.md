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
| `std::sys::checked` | `int value -> Result[int,Error]` | The value of a raw call, or its error. |
| `std::sys::exit` | `int code ->` | Stops the program with the status `code`, without the functions of `#pragma atexit`. |
| `std::sys::mmap` | `ptr address uint size int protection int flags int fd int file_offset -> Result[ptr,Error]` | Maps memory, as `mmap` in C. |
| `std::sys::munmap` | `ptr address uint size -> Result[bool,Error]` | Unmaps memory. |
| `std::sys::linux::read` | `ptr data uint len int fd -> int` | The raw call. |
| `std::sys::linux::write` | `ptr data uint len int fd -> int` | The raw call. |
| `std::sys::linux::openat` | `int dir ptr path int flags uint mode -> int` | The raw call, `openat` in C. |
| `std::sys::linux::close` | `int fd -> int` | The raw call, `close` in C. |
| `std::sys::linux::statx` | `int dir ptr path int flags uint mask ptr target -> int` | The raw call, `statx` in C. |
| `std::sys::linux::unlinkat` | `int dir ptr path int flags -> int` | The raw call, `unlinkat` in C. |
| `std::sys::linux::renameat2` | `int from_dir ptr from int to_dir ptr to uint flags -> int` | The raw call, `renameat2` in C. |
| `std::sys::linux::fchmod` | `int fd uint mode -> int` | The raw call, `fchmod` in C. |
| `std::sys::linux::mkdirat` | `int dir ptr path uint mode -> int` | The raw call, `mkdirat` in C. |
| `std::sys::linux::getdents64` | `ptr target uint len int fd -> int` | The raw call, `getdents64` in C. |
| `std::sys::linux::getpid` | `-> int` | The raw call, `getpid` in C. |
| `std::sys::linux::getcwd` | `ptr target uint len -> int` | The raw call, `getcwd` in C. |
| `std::sys::linux::chdir` | `ptr path -> int` | The raw call, `chdir` in C. |
| `std::sys::linux::fork` | `-> int` | The raw call, `fork` in C. |
| `std::sys::linux::execve` | `ptr path ptr words ptr variables -> int` | The raw call, `execve` in C. |
| `std::sys::linux::waitid` | `int kind int id ptr target int flags -> int` | The raw call, `waitid` in C. |
| `std::sys::linux::pipe2` | `ptr target int flags -> int` | The raw call, `pipe2` in C. |
| `std::sys::linux::dup3` | `int fd int target int flags -> int` | The raw call, `dup3` in C. |
| `std::sys::linux::fcntl` | `int fd int command int argument -> int` | The raw call, `fcntl` in C. |
| `std::sys::linux::ppoll` | `ptr files uint count ptr target -> int` | The raw call, `ppoll` in C. |
| `std::sys::linux::ioctl` | `int fd uint request ptr argument -> int` | The raw call. |
| `std::sys::linux::getrandom` | `ptr data uint len uint flags -> int` | The raw call, `getrandom` in C: the number of bytes written. |
| `std::sys::linux::clock_gettime` | `int clock ptr target -> int` | Writes the time of `clock` to `target`: its seconds, then its nanoseconds, two `int64` on every architecture. |
| `std::sys::linux::clock_nanosleep` | `int clock int flags ptr target ptr left -> int` | Waits, `clock_nanosleep` in C; the times are written as by `clock_gettime`. |
| `std::sys::linux::exit` | `int code ->` | The raw call, `exit_group`. |
| `std::sys::linux::mmap` | `ptr address uint size int protection int flags int fd int file_offset -> int` | The raw call. |
| `std::sys::linux::munmap` | `ptr address uint size -> int` | The raw call. |

`std::sys::read` and `std::sys::write` make the call again when a signal stops it before it does anything (`EINTR`); the raw calls give the error.

## Errors

`std::sys::Error`, in `std/sys/error`, is an `enum int32` of the values of `errno` on Linux, under their POSIX names, such as `Error::ENOENT`. The most common ones also have a readable name with the same value: `NOT_PERMITTED`, `NOT_FOUND`, `INTERRUPTED`, `INPUT_OUTPUT`, `BAD_DESCRIPTOR`, `WOULD_BLOCK`, `OUT_OF_MEMORY`, `PERMISSION_DENIED`, `BUSY`, `ALREADY_EXISTS`, `CROSS_DEVICE`, `NOT_A_DIRECTORY`, `IS_A_DIRECTORY`, `INVALID_ARGUMENT`, `TOO_MANY_FILES`, `NO_SPACE`, `READ_ONLY`, `BROKEN_PIPE`, `NAME_TOO_LONG`, `UNSUPPORTED` (`ENOSYS`), `DIRECTORY_NOT_EMPTY`, `ADDRESS_IN_USE`, `CONNECTION_RESET`, `TIMED_OUT` and `CONNECTION_REFUSED`.

| Word | Stack | Effect |
| --- | --- | --- |
| `:name` | `Error -> str` | The POSIX name, such as `"ENOENT"`. |
| `:message` | `Error -> str` | The text of `strerror`, such as `"No such file or directory"`. |
