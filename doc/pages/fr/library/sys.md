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
| `std::sys::exit` | `int code ->` | Arrête le programme avec le statut `code`, sans les fonctions de `#pragma atexit`. |
| `std::sys::mmap` | `ptr address uint size int protection int flags int fd int file_offset -> Result[ptr,Error]` | Projette de la mémoire, comme `mmap` en C. |
| `std::sys::munmap` | `ptr address uint size -> Result[bool,Error]` | Retire une projection. |
| `std::sys::linux::read` | `ptr data uint len int fd -> int` | L'appel brut. |
| `std::sys::linux::write` | `ptr data uint len int fd -> int` | L'appel brut. |
| `std::sys::linux::ioctl` | `int fd uint request ptr argument -> int` | L'appel brut. |
| `std::sys::linux::getrandom` | `ptr data uint len uint flags -> int` | L'appel brut, `getrandom` en C : le nombre d'octets écrits. |
| `std::sys::linux::clock_gettime` | `int clock ptr time -> int` | Écrit l'heure de `clock` dans `time` : ses secondes, puis ses nanosecondes, deux `int64` sur toutes les architectures. |
| `std::sys::linux::exit` | `int code ->` | L'appel brut, `exit_group`. |
| `std::sys::linux::mmap` | `ptr address uint size int protection int flags int fd int file_offset -> int` | L'appel brut. |
| `std::sys::linux::munmap` | `ptr address uint size -> int` | L'appel brut. |

## Erreurs

`std::sys::Error`, dans `std/sys/error`, est un `enum int32` des valeurs de `errno` sous Linux, sous leurs noms POSIX, comme `Error::ENOENT`. Les plus courantes ont aussi un nom lisible de même valeur : `NOT_PERMITTED`, `NOT_FOUND`, `INTERRUPTED`, `INPUT_OUTPUT`, `BAD_DESCRIPTOR`, `WOULD_BLOCK`, `OUT_OF_MEMORY`, `PERMISSION_DENIED`, `BUSY`, `ALREADY_EXISTS`, `CROSS_DEVICE`, `NOT_A_DIRECTORY`, `IS_A_DIRECTORY`, `INVALID_ARGUMENT`, `TOO_MANY_FILES`, `NO_SPACE`, `READ_ONLY`, `BROKEN_PIPE`, `NAME_TOO_LONG`, `UNSUPPORTED` (`ENOSYS`), `DIRECTORY_NOT_EMPTY`, `ADDRESS_IN_USE`, `CONNECTION_RESET`, `TIMED_OUT` et `CONNECTION_REFUSED`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `:name` | `Error -> str` | Le nom POSIX, comme `"ENOENT"`. |
| `:message` | `Error -> str` | Le texte de `strerror`, comme `"No such file or directory"`. |
