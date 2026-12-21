# fmt

`addin "std/fmt"` writes values as text, with a width, a base or a precision, to a buffer: an `array uint8`, such as an `alloc uint8 text 64 end`. Each function gives the `str` that it wrote, cut at the end of the buffer when the text does not fit, as `snprintf` does.

@example formatting

The options are a `std::fmt::Spec`. `fmt::spec` gives the default one, and the words below take a `Spec` first and give it changed, so they follow one another: `fmt::spec 16 fmt::base 8 fmt::width`.

| Word | Stack | Effect |
| --- | --- | --- |
| `fmt::spec` | `-> Spec` | Base 10, no width, filled with spaces, aligned right, 6 decimals. |
| `fmt::base` | `Spec uint -> Spec` | The base of the integers, from 2 to 16; another one stops the program. |
| `fmt::width` | `Spec uint -> Spec` | The smallest number of bytes, reached with the fill. |
| `fmt::fill` | `Spec uint8 -> Spec` | The byte of the fill, a space by default. |
| `fmt::left`, `fmt::right`, `fmt::center` | `Spec -> Spec` | Where the text goes in the width; centered, an odd fill puts the extra byte after it. |
| `fmt::plus` | `Spec -> Spec` | `+` before the numbers that are not negative. |
| `fmt::prefix` | `Spec -> Spec` | `0b`, `0o` or `0x` in the bases 2, 8 and 16; the other bases have none. |
| `fmt::zeros` | `Spec -> Spec` | Zeros after the sign and the prefix up to the width, `-0042`, where `'0' fmt::fill` writes `00-42`. |
| `fmt::upper` | `Spec -> Spec` | The digits `A` to `F`, and `INF` and `NAN`. |
| `fmt::precision` | `Spec uint -> Spec` | The decimals of a float, or the most bytes that `fmt::str` writes. |

| Word | Stack | Writes |
| --- | --- | --- |
| `fmt::int` | `int64 Spec array uint8 -> str` | A signed integer. |
| `fmt::uint` | `uint64 Spec array uint8 -> str` | An unsigned integer. |
| `fmt::float` | `float64 Spec array uint8 -> str` | A float with its decimals, 6 by default. |
| `fmt::shortest` | `float64 Spec array uint8 -> str` | The shortest decimals that read back as the float. |
| `fmt::scientific` | `float64 Spec array uint8 -> str` | The float in powers of ten: its shortest decimals, or as many as the precision. |
| `fmt::shortest32`, `fmt::scientific32` | `float32 Spec array uint8 -> str` | The same for a `float32`. |
| `fmt::str` | `str Spec array uint8 -> str` | The bytes of the string, at most the precision. |
| `fmt::bool` | `bool Spec array uint8 -> str` | `true` or `false`. |
| `fmt::ptr` | `ptr Spec array uint8 -> str` | The address in hexadecimal after `0x`, whatever the base; `null` is `(null)`. |

The other integers become an `int64` or a `uint64` with a cast: `@int64`, `@uint64`.

A float is written as `printf` writes it with `%f`: the digits of its exact value, the last one rounded to the nearest, a tie to the even one, so `2.5` with no decimal gives `2` and `0.1` with 20 decimals `0.10000000000000000555`. `-0.0` keeps its sign, the infinities are `inf` and `-inf`, and NaN is `nan`, or `-nan` when its sign bit is set. The width applies to them, `fmt::zeros` does not.

`fmt::shortest` writes the fewest decimals that read back as the same float, the closest to its value when there are several, as Python writes them: `0.1`, `2.5`, `1.0`, `100.0`, then in powers of ten below `0.0001` and from `1e+16`: `1e-05`, `1.5e+300`, `5e-324`. A `float32` has its own: `0.1 @float32 fmt::spec text fmt::shortest32` writes `0.1`, where its `float64` is `0.10000000149011612`. `fmt::scientific` always writes a power of ten, of at least two digits: `2.5e+00`, `1e-07`. With `fmt::precision`, it writes that many decimals after the first digit, from the exact value as `%e` in C does: `2.500e+00`, and `0.1` with 20 decimals `1.00000000000000005551e-01`. They are found by Ryu, by Ulf Adams; `fmt::upper` writes `E`, `INF` and `NAN`.

## format

`fmt::format` (`str text va_list args array uint8 buffer -> str`) writes `text` to `buffer`, each hole `{}` filled with a value of `args` (see [Variadic functions](variadics)): the text written, cut at the end of the buffer as `snprintf` does. `io::printf` writes it to the standard output, whatever its length, with `addin "std/io/printf"` (see [io](library/io)).

@example format_holes

A hole without a number takes the next value, `{1}` takes the value 1, and both mix: `"{} {0} {}"` writes the values 0, 0 and 1. The values that no hole takes are left. `{{` and `}}` write a brace. After `:`, the options are `[[fill]align][+][#][0][width][.precision][letter]`:

| Option | Effect |
| --- | --- |
| `<`, `>`, `^` | To the left, to the right, centered in the width; a fill byte before them, such as `*^`, takes the place of the spaces. The `str`, `bool` and `{:c}` go to the left by default, the numbers to the right. |
| `+` | `+` before the numbers that are not negative. |
| `#` | `0b`, `0o` or `0x` before an integer in base 2, 8 or 16. |
| `0` | Zeros after the sign and the prefix, up to the width: `-0042`. |
| width | The smallest number of bytes. |
| `.precision` | The decimals of a float, the most bytes of a `str`. |
| `b`, `o`, `x`, `X` | An integer in base 2, 8 or 16, `X` with uppercase digits. |
| `c` | An integer from 0 to 255 as the byte of that code. |
| `e`, `E` | A float in powers of ten, as `fmt::scientific`. |

A float without a precision is written with its shortest decimals, as `fmt::shortest`. A hole that cannot be filled stops the program as `unwrap` does, with the place of the call of `format`: a value that is missing, a type without `:format`, options or a letter that are not known or do not apply to the value, `{:c}` above 255, a float with more than 1000 decimals, or a `}` alone. A message longer than 200 bytes, with a long type name, is cut and ends with `...`. `fmt::format_to` (`str text va_list args fn str ptr end sink ptr context str place`) gives each piece of text to `sink` with `context`, as `io::printf` does; `place` is the place of the errors, `here` or the one that a function of `#pragma caller_place` is given.

## Formatting a type

A value is written by its method `:format`, that of the model `fmt::Format` (see [Models](models)): `fn Point:format ptr fmt::Formatter f ptr Point self as … end`. The integers, the floats, `bool`, `str` and `ptr` have one; a type without one stops the program when a hole takes it. The method writes with its `fmt::Formatter`:

| Word | Stack | Effect |
| --- | --- | --- |
| `fmt::Formatter:write` | `str text ptr Formatter ->` | Writes `text` as it is. |
| `fmt::Formatter:pad` | `str text ptr Formatter ->` | Writes `text` in the width of the hole, cut at its precision: to the left unless the hole says otherwise. |
| `fmt::Formatter:spec` | `ptr Formatter -> Spec` | The options of the hole. |
| `fmt::Formatter:fail` | `str message ptr Formatter ->` | Stops the program with the place of the call of `format` and `message`. |
