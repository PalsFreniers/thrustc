# str

`addin "std/str"` travaille sur les chaînes : il les cherche, les coupe, les compare, y lit des nombres et décode leurs caractères UTF-8. Ses mots sont dans `std::str`, dans l'ordre de la lecture : `text "b" str::find`. Ils comptent des octets, seul `str::utf8` connaît les caractères , et seule `str::String` prend de la mémoire.

@example text_functions

## Chercher

| Mot | Pile | Effet |
| --- | --- | --- |
| `str::find` | `str text str needle -> Option[uint]` | L'octet où `needle` commence la première fois ; un `needle` vide est en 0. |
| `str::rfind` | `str text str needle -> Option[uint]` | L'octet où il commence la dernière fois ; un `needle` vide est à la fin. |
| `str::contains` | `str text str needle -> bool` | Si `needle` est dans `text`. |
| `str::starts_with`, `str::ends_with` | `str text str part -> bool` | Si `text` commence ou finit par `part`. |
| `str::count` | `str text str needle -> uint` | Le nombre de fois où `needle` est dans `text`, sans chevauchement ; un `needle` vide compte `text.len` + 1 fois. |

## Couper

| Mot | Pile | Effet |
| --- | --- | --- |
| `str::slice` | `str text uint first uint last -> str` | Les octets de `first` à `last`, `last` exclu ; des bornes hors de la chaîne arrêtent le programme. |
| `str::trim`, `str::trim_start`, `str::trim_end` | `str text -> str` | Sans les espaces, `\t`, `\n`, `\v`, `\f` et `\r` autour, avant ou après. |
| `str::split` | `str text str separator -> str::Split` | Les parties entre les séparateurs : `a,,b` donne `a`, une partie vide et `b`. Un séparateur vide donne tout le texte. |
| `str::lines` | `str text -> str::Split` | Les lignes, sans `\r` à leur fin, et sans partie vide après le dernier `\n`. |
| `str::Split:next` | `ptr str::Split -> Option[str]` | La partie suivante, `none` après la dernière. |

Un `str::Split` change en donnant ses parties : un binding se donne à `:next` avec `addrof`, comme dans l'exemple.

## Comparer

| Mot | Pile | Effet |
| --- | --- | --- |
| `str::compare` | `str a str b -> int` | -1 quand `a` vient avant `b`, 0 quand elles sont égales, 1 quand elle vient après : octet par octet, une chaîne avant les plus longues qui commencent par elle. |
| `str::equal` | `str a str b -> bool` | Si elles ont les mêmes octets. Les opérateurs `=` et `!=` sur deux `str` font de même. |
| `str::compare_ascii` | `str a str b -> int` | Comme `compare`, avec `A` à `Z` lus comme `a` à `z`. |

## Nombres

| Mot | Pile | Effet |
| --- | --- | --- |
| `str::parse_int` | `str text uint base -> Result[int64,str::ParseError]` | L'entier signé de `text` en base `base`, de 2 à 16. |
| `str::parse_uint` | `str text uint base -> Result[uint64,str::ParseError]` | L'entier non signé, sans `-`. |
| `str::parse_float` | `str text -> Result[float64,str::ParseError]` | Le flottant le plus proche du nombre décimal de `text`. |

Les espaces autour du nombre sont ignorés, un `+` ou un `-` peut le précéder, puis le préfixe de la base, `0x`, `0o` ou `0b`, et un `_` peut venir entre deux chiffres : ` -0x1_ff ` en base 16 vaut -511. Une base hors de 2 à 16 arrête le programme. `str::ParseError` dit pourquoi une chaîne n'est pas un nombre :

| Erreur | Quand |
| --- | --- |
| `EMPTY` | Rien que des espaces. |
| `INVALID_DIGIT` | Un octet qui n'est pas un chiffre de la base, un signe ou un `_` mal placé, ou un `-` pour `parse_uint`, même devant 0. |
| `OVERFLOW` | Un nombre trop grand pour le type. |

`str::parse_float` lit les nombres décimaux de `strtod` : des espaces autour, un signe, des chiffres avec un point qui peut les commencer ou les finir (`.5`, `5.`), un exposant (`-2e10`, `1.5E+3`), et `_` entre deux chiffres, ou `inf`, `infinity` et `nan` dans n'importe quelle casse. Les flottants hexadécimaux ne sont pas lus. Le résultat est le flottant le plus proche du nombre, une égalité allant au pair, comme le donne `strtod` : les 800 premiers chiffres significatifs comptent exactement, et au-delà seulement le fait qu'ils soient tous nuls. Un nombre au-delà du plus grand flottant donne `OVERFLOW`, et un nombre sous la moitié du plus petit subnormal donne 0, avec son signe.

## UTF-8

| Mot | Pile | Effet |
| --- | --- | --- |
| `str::utf8::decode` | `str text uint i -> uint32 uint` | Le point de code à l'octet `i` et son nombre d'octets ; `i` hors de la chaîne arrête le programme. |
| `str::utf8::count` | `str text -> uint` | Les caractères de `text`. |
| `str::utf8::valid` | `str text -> bool` | Si `text` est de l'UTF-8 valide. |

Une séquence invalide, comme un octet seul, une séquence coupée, une séquence plus longue que nécessaire, un surrogate ou une valeur au-delà de U+10FFFF, vaut U+FFFD sur un octet : le décodage reprend à l'octet suivant, et elle compte pour un caractère.

## String

Une `str::String` contient des octets qui grandissent : ses champs `data`, `len` et `capacity` sont ses octets, et `pool` est l'arène de sa mémoire, null pour le tas. Ses méthodes la prennent par pointeur, `addrof s :append`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `str::new` | `-> str::String` | Une chaîne vide sur le tas ; elle prend de la mémoire en grandissant. |
| `str::new_in` | `ptr mem::Arena pool -> str::String` | Une chaîne vide dans une arène : sa mémoire part avec l'arène. |
| `:append` | `str text ptr String` | Ajoute `text`. |
| `:push` | `uint8 byte ptr String` | Ajoute un octet. |
| `:push_char` | `uint32 code ptr String` | Ajoute les octets UTF-8 d'un point de code ; un surrogate ou une valeur au-delà de U+10FFFF ajoute U+FFFD. |
| `:insert` | `uint place str text ptr String` | Met `text` à l'octet `place` ; `place` après la fin arrête le programme. |
| `:remove` | `uint first uint last ptr String` | Retire les octets de `first` à `last`, `last` exclu ; des bornes hors de la chaîne arrêtent le programme. |
| `:truncate` | `uint size ptr String` | Garde les `size` premiers octets ; un `size` plus long ne change rien. |
| `:pop` | `ptr String -> Option[uint8]` | Retire le dernier octet et le donne, `none` quand la chaîne est vide. |
| `:clear` | `ptr String` | Vide la chaîne et garde sa mémoire. |
| `:reserve` | `uint extra ptr String` | De la place pour `extra` octets de plus. |
| `:view` | `ptr String -> str` | Ses octets en `str`, valable jusqu'à ce qu'elle grandisse ou soit libérée. |
| `:free` | `ptr String` | Rend sa mémoire du tas, et la vide ; la mémoire d'une arène part avec l'arène. |

La capacité double quand elle est trop petite, 16 octets au moins. Une mémoire que le système refuse arrête le programme avec `std::str::String: the system refused memory`. Rien n'empêche une copie d'une `String` d'utiliser sa mémoire après un `:free` : une chaîne s'utilise par un seul binding. `std::io::read_line_to` lit toute une ligne dans une `String`.
