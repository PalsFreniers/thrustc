# Syntax

A source file is a sequence of **words** separated by whitespace. A word is anything that is not a space: `+`, `dup`, `->` and `,Body.pos.x` are single words. Keywords, such as `if` or `fn`, are reserved words.

## Comments

`//` starts a comment that ends with the line. `/*` starts a block comment that ends at the next `*/`, possibly on another line; block comments do not nest. Like `//`, `/*` only starts a comment at the beginning of a word.

The comment right above a declaration, without an empty line between them, documents it: the language server shows it when the mouse is over a use of the name, see [Command line](cli#language-server).

```thrust
/**
 * Adds two numbers.
 * @param a the first one
 */
fn add int a int b -> int as a b + end

// The largest size.
const LIMIT 10 end
```

## Literals

@example literals

| Literal | Type | Notes |
| --- | --- | --- |
| `42`, `-7` | `int` | `uint` when the value only fits in `uint`, an error when it fits in neither. |
| `0x2A`, `0b101`, `0o17`, `0d42` | `int` | Hexadecimal, binary, octal and decimal. |
| `'a'`, `'\n'` | `int` | The code of the character. |
| `1.5`, `2.0`, `1e-3`, `5E4`, `+inf`, `-inf`, `nan` | `float64` | A float has a point, an exponent, or is one of the three special values. |
| `"text"` | `str` | A length and the bytes, see [Types](types). |
| `"text"C` | `ptr uint8` | The bytes followed by a zero, for C functions. |
| `true`, `false` | `bool` | |
| `null` | `ptr` | The address 0. |

Strings and characters know the escapes `\n`, `\t`, `\r`, `\a`, `\b`, `\f`, `\v`, `\\`, `\'`, `\"`, `\xHH` and the octal `\ooo`. A backslash at the end of a line joins the next line, and a string can span several lines.

## Special words

| Word | Pushes |
| --- | --- |
| `#v` | The arguments of the program, its name first, as an `array str`, see [crt](library/crt). |
| `#e` | The environment of the program, as an `array str`. |
| `!?!` | The place in the source, `file:line:column`, as a `str`. |

## Blocks

Every construct that has a body ends with `end`: functions, macros, constants, structs, branches, loops, bindings and `at`. They nest freely.
