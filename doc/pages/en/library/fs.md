# fs

`addin "std/fs"` works on files. Its words are in `std::fs`, the path comes first, and they give a `Result` with a [`std::sys::Error`](library/sys): `try` and `unwrap` take it, see [Option and Result](options).

@example files

## Whole files

| Word | Stack | Effect |
| --- | --- | --- |
| `fs::read_file` | `str path ptr str::String target -> Result[uint,Error]` | Adds the bytes of the file to `target`: their number. On an error, `target` stays as it was. |
| `fs::write_file` | `str path str text -> Result[bool,Error]` | Makes the file hold `text`, created or replaced. |
| `fs::append_file` | `str path str text -> Result[bool,Error]` | Adds `text` at the end of the file, created when it does not exist. |

## Opening

`path options fs::open` gives a `Result[fs::File,Error]`. Three options are ready: `fs::to_read`, `fs::to_write`, which creates the file or empties it, and `fs::to_append`, which creates it or writes at its end. The others start from `fs::options`, which allows nothing, and the words that follow it:

| Word | Effect |
| --- | --- |
| `fs::reading` | The file can be read. |
| `fs::writing` | The file can be written. |
| `fs::creating` | It is created when it does not exist, with the permissions 0666 without those of the umask. |
| `fs::truncating` | Its old bytes go; it needs `fs::writing`. |
| `fs::appending` | The file can be written, and each write goes at its end. |

For example, `path fs::options fs::reading fs::writing fs::open` changes a file in place. Options without reading nor writing are the error `INVALID_ARGUMENT`. The programs started by this one do not get its files.

## fs::File

A `fs::File` is a file descriptor, its member `fd`, without a buffer: each word calls the system. `file.fd reader :init` reads it through a [`io::Reader`](library/io), by lines for example, and `file.fd writer :init` writes it through a `io::Writer`, whose `:flush` comes before the `:close`.

| Word | Stack | Effect |
| --- | --- | --- |
| `:read` | `array uint8 buffer File -> Result[uint,Error]` | Reads at most `buffer.len` bytes: the number read, 0 at the end. |
| `:write` | `str text File -> Result[bool,Error]` | Writes all the bytes of `text`; on an error, some of them may be written. |
| `:stat` | `File -> Result[fs::Stat,Error]` | What the system knows about the file. |
| `:close` | `File -> Result[bool,Error]` | Closes the file. Its file descriptor may then become another file: do not use it again. |

## Managing files

| Word | Stack | Effect |
| --- | --- | --- |
| `fs::exists` | `str path -> Result[bool,Error]` | Whether the path leads to a file of any type. An error is a path that the system refuses to look at. |
| `fs::stat` | `str path -> Result[fs::Stat,Error]` | What the system knows about the file; a symbolic link gives the file it leads to. |
| `fs::link_stat` | `str path -> Result[fs::Stat,Error]` | The same, with a symbolic link as itself. |
| `fs::copy` | `str from str target -> Result[bool,Error]` | Copies the bytes and the permissions of a file to `target`, created or replaced. A file copied onto itself is the error `INVALID_ARGUMENT`. |
| `fs::rename` | `str from str target -> Result[bool,Error]` | Gives the file the path `target`, in place of the file that was there. Two file systems are the error `CROSS_DEVICE`. |
| `fs::remove` | `str path -> Result[bool,Error]` | Removes a file, a symbolic link as itself; a directory is the error `IS_A_DIRECTORY`. |

`fs::Stat` has the members `size`, `kind`, `permissions` (the 12 bits of `chmod`), `modified` and `nanoseconds` (the last change, since 1970), `device` and `inode` (the same for two paths of one file). It needs Linux 4.11. `kind` is a `fs::Kind`: `FILE`, `DIRECTORY`, `LINK`, `PIPE`, `SOCKET`, `CHARACTER_DEVICE`, `BLOCK_DEVICE` or `UNKNOWN`.

A path is copied on the heap during the call, for the zero that the system wants at its end. A path with a zero inside is the error `INVALID_ARGUMENT`, and memory that the system refuses is `OUT_OF_MEMORY`.
