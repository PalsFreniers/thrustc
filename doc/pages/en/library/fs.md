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

## Directories

@example directories

| Word | Stack | Effect |
| --- | --- | --- |
| `fs::create_dir` | `str path -> Result[bool,Error]` | Makes a directory, with the permissions 0777 without those of the umask. One that exists is the error `ALREADY_EXISTS`. |
| `fs::create_dirs` | `str path -> Result[bool,Error]` | Makes a directory and those before it that do not exist; nothing to do is not an error. |
| `fs::remove_dir` | `str path -> Result[bool,Error]` | Removes an empty directory. |
| `fs::remove_all` | `str path -> Result[bool,Error]` | Removes a file, or a directory with all that it holds. |
| `fs::read_dir` | `str path -> Result[fs::Dir,Error]` | Starts reading a directory. |
| `fs::Dir:next` | `ptr fs::Dir -> Result[Option[fs::Entry],Error]` | The next entry, `none` after the last one. |
| `fs::Dir:close` | `ptr fs::Dir -> Result[bool,Error]` | Ends the reading and gives back its memory. |

A `fs::Entry` has a `name`, without the path of the directory and valid until the next `:next`, and a `kind`, where a link is a `LINK`. The entries come in the order of the system, without `.` and `..`.

`fs::remove_all` removes a symbolic link, never what it leads to, even when another program changes the directories meanwhile. It stops at the first error, and what it has removed is lost. `/` and the paths that end with `.` or `..` are the error `INVALID_ARGUMENT`, before anything is removed. It keeps a file descriptor for each level: about 1000 levels are the error `TOO_MANY_FILES`.

## Paths

The words of `std::fs::path` only read the text of a path, without the system. The `/` at the end of a path do not count.

| Word | Stack | Effect |
| --- | --- | --- |
| `fs::path::join` | `str part ptr str::String target ->` | Adds `part` to the path in `target`, with one `/` between them. A `part` that starts with `/` takes the place of the path. |
| `fs::path::name` | `str path -> Option[str]` | The last part: `b.txt` for `/a/b.txt`. |
| `fs::path::parent` | `str path -> Option[str]` | The path without its last part: `/a` for `/a/b.txt`, an empty string for `b.txt`. |
| `fs::path::extension` | `str path -> Option[str]` | What follows the last `.` of the last part: `txt` for `/a/b.txt`. `none` without one, and for `.bashrc`. |

`/` and an empty path have no name and no parent. The strings given are parts of `path`.
