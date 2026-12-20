# sys

`addin "std/sys"` donne accès au système. Il a deux niveaux :

- `std::sys::linux`, dans `std/sys/linux`, fait les appels système de Linux et rend ce que rend le noyau : un nombre négatif est une erreur, `-errno` ;
- `std::sys`, dans `std/sys/calls`, fait les mêmes appels et rend un `std::result::Result` avec une `std::sys::Error`, voir [Option et Result](options).

La donnée vient d'abord et le descripteur de fichier en dernier, au sommet de la pile :

@example system_calls

| Mot | Pile | Effet |
| --- | --- | --- |
| `std::sys::read` | `array uint8 buffer int fd -> Result[uint,Error]` | Lit au plus `buffer.len` octets de `fd` : le nombre lu, 0 à la fin. |
| `std::sys::write` | `str data int fd -> Result[uint,Error]` | Écrit les octets de `data` sur `fd` : le nombre écrit. |
| `std::sys::checked` | `int value -> Result[int,Error]` | La valeur d'un appel brut, ou son erreur. |
| `std::sys::exit` | `int code ->` | Arrête le programme avec le statut `code`, sans les fonctions de `#pragma atexit`. |
| `std::sys::mmap` | `ptr address uint size int protection int flags int fd int file_offset -> Result[ptr,Error]` | Projette de la mémoire, comme `mmap` en C. |
| `std::sys::munmap` | `ptr address uint size -> Result[bool,Error]` | Retire une projection. |
| `std::sys::linux::read` | `ptr data uint len int fd -> int` | L'appel brut. |
| `std::sys::linux::write` | `ptr data uint len int fd -> int` | L'appel brut. |
| `std::sys::linux::openat` | `int dir ptr path int flags uint mode -> int` | L'appel brut, `openat` en C. |
| `std::sys::linux::close` | `int fd -> int` | L'appel brut, `close` en C. |
| `std::sys::linux::statx` | `int dir ptr path int flags uint mask ptr target -> int` | L'appel brut, `statx` en C. |
| `std::sys::linux::unlinkat` | `int dir ptr path int flags -> int` | L'appel brut, `unlinkat` en C. |
| `std::sys::linux::renameat2` | `int from_dir ptr from int to_dir ptr to uint flags -> int` | L'appel brut, `renameat2` en C. |
| `std::sys::linux::fchmod` | `int fd uint mode -> int` | L'appel brut, `fchmod` en C. |
| `std::sys::linux::mkdirat` | `int dir ptr path uint mode -> int` | L'appel brut, `mkdirat` en C. |
| `std::sys::linux::getdents64` | `ptr target uint len int fd -> int` | L'appel brut, `getdents64` en C. |
| `std::sys::linux::getpid` | `-> int` | L'appel brut, `getpid` en C. |
| `std::sys::linux::getcwd` | `ptr target uint len -> int` | L'appel brut, `getcwd` en C. |
| `std::sys::linux::chdir` | `ptr path -> int` | L'appel brut, `chdir` en C. |
| `std::sys::linux::fork` | `-> int` | L'appel brut, `fork` en C. |
| `std::sys::linux::execve` | `ptr path ptr words ptr variables -> int` | L'appel brut, `execve` en C. |
| `std::sys::linux::waitid` | `int kind int id ptr target int flags -> int` | L'appel brut, `waitid` en C. |
| `std::sys::linux::pipe2` | `ptr target int flags -> int` | L'appel brut, `pipe2` en C. |
| `std::sys::linux::dup3` | `int fd int target int flags -> int` | L'appel brut, `dup3` en C. |
| `std::sys::linux::fcntl` | `int fd int command int argument -> int` | L'appel brut, `fcntl` en C. |
| `std::sys::linux::ppoll` | `ptr files uint count ptr target -> int` | L'appel brut, `ppoll` en C. |
| `std::sys::linux::ioctl` | `int fd uint request ptr argument -> int` | L'appel brut. |
| `std::sys::linux::getrandom` | `ptr data uint len uint flags -> int` | L'appel brut, `getrandom` en C : le nombre d'octets écrits. |
| `std::sys::linux::clock_gettime` | `int clock ptr target -> int` | Écrit l'heure de `clock` dans `target` : ses secondes, puis ses nanosecondes, deux `int64` sur toutes les architectures. |
| `std::sys::linux::clock_nanosleep` | `int clock int flags ptr target ptr left -> int` | Attend, `clock_nanosleep` en C ; les temps sont écrits comme par `clock_gettime`. |
| `std::sys::linux::exit` | `int code ->` | L'appel brut, `exit_group`. |
| `std::sys::linux::mmap` | `ptr address uint size int protection int flags int fd int file_offset -> int` | L'appel brut. |
| `std::sys::linux::munmap` | `ptr address uint size -> int` | L'appel brut. |

`std::sys::read` et `std::sys::write` refont l'appel quand un signal l'arrête avant qu'il ait rien fait (`EINTR`) ; les appels bruts donnent l'erreur.

## Erreurs

`std::sys::Error`, dans `std/sys/error`, est un `enum int32` des valeurs de `errno` sous Linux, sous leurs noms POSIX, comme `Error::ENOENT`. Les plus courantes ont aussi un nom lisible de même valeur : `NOT_PERMITTED`, `NOT_FOUND`, `INTERRUPTED`, `INPUT_OUTPUT`, `BAD_DESCRIPTOR`, `WOULD_BLOCK`, `OUT_OF_MEMORY`, `PERMISSION_DENIED`, `BUSY`, `ALREADY_EXISTS`, `CROSS_DEVICE`, `NOT_A_DIRECTORY`, `IS_A_DIRECTORY`, `INVALID_ARGUMENT`, `TOO_MANY_FILES`, `NO_SPACE`, `READ_ONLY`, `BROKEN_PIPE`, `NAME_TOO_LONG`, `UNSUPPORTED` (`ENOSYS`), `DIRECTORY_NOT_EMPTY`, `ADDRESS_IN_USE`, `CONNECTION_RESET`, `TIMED_OUT` et `CONNECTION_REFUSED`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `:name` | `Error -> str` | Le nom POSIX, comme `"ENOENT"`. |
| `:message` | `Error -> str` | Le texte de `strerror`, comme `"No such file or directory"`. |
