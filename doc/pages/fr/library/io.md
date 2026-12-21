# io

`addin "std/io"` donne l'entrée et la sortie du programme, sous Linux. Les types intégrés ont les méthodes `:print`, `:println`, `:eprint` et `:eprintln` : `:print` écrit la valeur sur la sortie standard, `:eprint` sur la sortie d'erreur, et `ln` ajoute un retour à la ligne. Un `sys::Error` les a aussi, et écrit son message.

@example input_output

| Type | Écrit |
| --- | --- |
| `int`, `int8` … `int64`, `uint`, `uint8` … `uint64` | En décimal, `-` devant une valeur négative ; un `uint8` est un nombre. |
| `float32`, `float64` | Avec 6 décimales, comme [`fmt::float`](library/fmt). |
| `bool` | `true` ou `false`. |
| `str` | Ses octets. |
| `ptr` | En hexadécimal, `0xff` ; `null` donne `(null)`. |

La sortie standard passe par un tampon de 4 Kio, comme en C : sur un terminal elle va au système à chaque ligne, sinon quand le tampon est plein. Elle y va aussi quand le programme se termine, comme une fonction de `#pragma atexit` de priorité 0, après les autres ; elle est prête avant les fonctions de `#pragma atinit`, et avec `std::io::flush`. La sortie d'erreur n'a pas de tampon.

Une écriture qui échoue n'arrête pas le programme : ses octets sont perdus, et le writer garde la première erreur pour le prochain flush.

| Mot | Pile | Effet |
| --- | --- | --- |
| `std::io::printf` | `str text va_list args ->` | Écrit `text` sur la sortie standard, ses trous `{}` remplis par les valeurs de `args`, comme le fait [`fmt::format`](library/fmt), quelle que soit sa longueur ; avec `addin "std/io/printf"`, qui apporte `std/fmt/format`. |
| `std::io::eprintf` | `str text va_list args ->` | La même chose sur la sortie d'erreur. |
| `std::io::flush` | `-> Result[bool,std::sys::Error]` | Donne le tampon de la sortie standard au système : la première erreur depuis le dernier flush. |
| `std::io::read` | `array uint8 buffer -> Result[uint,std::sys::Error]` | Lit au plus `buffer.len` octets de l'entrée standard : le nombre d'octets lus, 0 à la fin. |
| `std::io::read_line` | `array uint8 buffer -> Result[uint,std::sys::Error]` | Lit une ligne avec son `\n` : le nombre d'octets lus, 0 à la fin. Une ligne plus longue que `buffer` donne ce qui tient, sans `\n`, et l'appel suivant donne la suite. |
| `std::io::read_line_to` | `ptr std::str::String line -> Result[uint,std::sys::Error]` | Ajoute toute une ligne avec son `\n` à `line`, qui grandit : le nombre d'octets lus, 0 à la fin. |

`io::read`, `io::read_line` et `io::read_line_to` partagent le tampon de `io::stdin`, un reader, et peuvent donc se mélanger. Une ligne vide donne 1, son `\n`, et seule la fin de l'entrée donne 0 :

```thrust
addin "std/io"
use std

alloc uint8 line 64 end

// Chaque ligne de l'entrée standard, numérotée.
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

Un `std::io::Writer` est un descripteur de fichier avec un tampon de 4 Kio. `std::io::stdout` et `std::io::stderr` sont les writers de la sortie standard et de la sortie d'erreur.

| Mot | Pile | Effet |
| --- | --- | --- |
| `std::io::Writer:init` | `int fd ptr Writer ->` | Donne au writer le descripteur `fd`, un tampon vide et aucune erreur. |
| `std::io::Writer:write` | `str text ptr Writer ->` | Écrit les octets de `text`. |
| `std::io::Writer:flush` | `ptr Writer -> Result[bool,std::sys::Error]` | Donne le tampon au système : la première erreur depuis le dernier flush, qu'il oublie. |

## Readers

Un `std::io::Reader` est un descripteur de fichier avec un tampon de 4 Kio. `std::io::stdin` est le reader de l'entrée standard. Un reader prend au système plus qu'il ne donne : un descripteur se lit donc par un seul reader.

| Mot | Pile | Effet |
| --- | --- | --- |
| `std::io::Reader:init` | `int fd ptr Reader ->` | Donne au reader le descripteur `fd` et un tampon vide. |
| `std::io::Reader:read` | `array uint8 buffer ptr Reader -> Result[uint,std::sys::Error]` | Comme `io::read`. |
| `std::io::Reader:read_line` | `array uint8 buffer ptr Reader -> Result[uint,std::sys::Error]` | Comme `io::read_line`. |
| `std::io::Reader:read_line_to` | `ptr std::str::String line ptr Reader -> Result[uint,std::sys::Error]` | Comme `io::read_line_to`. |
