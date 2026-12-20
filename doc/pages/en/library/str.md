# str

`addin "std/str"` works on strings: it searches them, cuts them, compares them, reads numbers from them and decodes their UTF-8 characters. Its words are in `std::str`, in the order of the reading: `text "b" str::find`. They count bytes, and only `str::utf8` knows characters, and only `str::String` takes memory.

@example text_functions

## Searching

| Word | Stack | Effect |
| --- | --- | --- |
| `str::find` | `str text str needle -> Option[uint]` | The byte where `needle` starts the first time; an empty `needle` is at 0. |
| `str::rfind` | `str text str needle -> Option[uint]` | The byte where it starts the last time; an empty `needle` is at the end. |
| `str::contains` | `str text str needle -> bool` | Whether `needle` is in `text`. |
| `str::starts_with`, `str::ends_with` | `str text str part -> bool` | Whether `text` starts or ends with `part`. |
| `str::count` | `str text str needle -> uint` | The times that `needle` is in `text`, without overlaps; an empty `needle` counts `text.len` + 1 times. |

## Cutting

| Word | Stack | Effect |
| --- | --- | --- |
| `str::slice` | `str text uint first uint last -> str` | The bytes from `first` to `last`, `last` excluded; bounds out of the string stop the program. |
| `str::trim`, `str::trim_start`, `str::trim_end` | `str text -> str` | Without the spaces, `\t`, `\n`, `\v`, `\f` and `\r` around, before or after. |
| `str::split` | `str text str separator -> str::Split` | The parts between the separators: `a,,b` gives `a`, an empty part and `b`. An empty separator gives the whole text. |
| `str::lines` | `str text -> str::Split` | The lines, without a `\r` at their end, and without an empty part after the last `\n`. |
| `str::Split:next` | `ptr str::Split -> Option[str]` | The next part, `none` after the last one. |

A `str::Split` changes as it gives its parts: a binding of one is given to `:next` with `addrof`, as in the example.

## Comparing

| Word | Stack | Effect |
| --- | --- | --- |
| `str::compare` | `str a str b -> int` | -1 when `a` comes before `b`, 0 when they are equal, 1 when it comes after: byte by byte, a string before the longer ones that start with it. |
| `str::equal` | `str a str b -> bool` | Whether they have the same bytes. The operators `=` and `!=` on two `str` do the same. |
| `str::compare_ascii` | `str a str b -> int` | As `compare`, with `A` to `Z` read as `a` to `z`. |

## Numbers

| Word | Stack | Effect |
| --- | --- | --- |
| `str::parse_int` | `str text uint base -> Result[int64,str::ParseError]` | The signed integer of `text` in `base`, from 2 to 16. |
| `str::parse_uint` | `str text uint base -> Result[uint64,str::ParseError]` | The unsigned integer, without `-`. |
| `str::parse_float` | `str text -> Result[float64,str::ParseError]` | The float nearest to the decimal number of `text`. |

The spaces around the number are ignored, a `+` or a `-` can come before it, then the prefix of the base, `0x`, `0o` or `0b`, and a `_` can come between two digits: ` -0x1_ff ` in base 16 is -511. A base out of 2 to 16 stops the program. `str::ParseError` says why a string is not a number:

| Error | When |
| --- | --- |
| `EMPTY` | Nothing but spaces. |
| `INVALID_DIGIT` | A byte that is not a digit of the base, a sign or a `_` out of its place, or a `-` for `parse_uint`, even before 0. |
| `OVERFLOW` | A number too large for the type. |

`str::parse_float` reads the decimal numbers of `strtod`: spaces around, a sign, digits with a point that can start or end them (`.5`, `5.`), an exponent (`-2e10`, `1.5E+3`), and `_` between two digits, or `inf`, `infinity` and `nan` in any case. Hexadecimal floats are not read. The result is the float nearest to the number, a tie going to the even one, as `strtod` gives it: the first 800 significant digits count exactly, and past them only whether they are all zeros. A number past the largest float is `OVERFLOW`, and one below half of the smallest subnormal is 0, with its sign.

## UTF-8

| Word | Stack | Effect |
| --- | --- | --- |
| `str::utf8::decode` | `str text uint i -> uint32 uint` | The code point at byte `i` and the number of its bytes; `i` out of the string stops the program. |
| `str::utf8::count` | `str text -> uint` | The characters of `text`. |
| `str::utf8::valid` | `str text -> bool` | Whether `text` is valid UTF-8. |

An invalid sequence, such as a lone byte, a cut sequence, a sequence longer than needed, a surrogate or a value past U+10FFFF, is U+FFFD on one byte: decoding goes on at the next byte, and it counts as one character.

## String

A `str::String` holds bytes that grow: its fields `data`, `len` and `capacity` are its bytes, and `pool` is the arena of its memory, null for the heap. Its methods take it by pointer, `addrof s :append`.

| Word | Stack | Effect |
| --- | --- | --- |
| `str::new` | `-> str::String` | An empty string on the heap; it takes memory when it grows. |
| `str::new_in` | `ptr mem::Arena pool -> str::String` | An empty string in an arena: its memory goes with the arena. |
| `:append` | `str text ptr String` | Adds `text`. |
| `:push` | `uint8 byte ptr String` | Adds a byte. |
| `:push_char` | `uint32 code ptr String` | Adds the UTF-8 bytes of a code point; a surrogate or a value past U+10FFFF adds U+FFFD. |
| `:insert` | `uint place str text ptr String` | Puts `text` at byte `place`; `place` past the end stops the program. |
| `:remove` | `uint first uint last ptr String` | Removes the bytes from `first` to `last`, `last` excluded; bounds out of the string stop the program. |
| `:truncate` | `uint size ptr String` | Keeps the first `size` bytes; a longer `size` changes nothing. |
| `:pop` | `ptr String -> Option[uint8]` | Removes the last byte and gives it, `none` when the string is empty. |
| `:clear` | `ptr String` | Empties the string and keeps its memory. |
| `:reserve` | `uint extra ptr String` | Room for `extra` more bytes. |
| `:view` | `ptr String -> str` | Its bytes as a `str`, valid until it grows or is freed. |
| `:free` | `ptr String` | Gives back its memory of the heap, and empties it; the memory of an arena goes with the arena. |

The capacity doubles when it is too small, 16 bytes at least. Memory that the system refuses stops the program with `std::str::String: the system refused memory`. Nothing keeps a copy of a `String` from using its memory after a `:free`: one string is used through one binding. `std::io::read_line_to` reads a whole line into a `String`.
