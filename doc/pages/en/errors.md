# Errors

Every error and warning of the compiler has a code, shown in its label:

```text
[ERROR E0101] hello.thrt:3:19 => unclosed string literal
    3 | fn main -> int as "hello
      |                   ^~~~~~
[HELP] close the string with `"`, and write a `"` inside it as `\"`
aborting due to 1 previous error
For more information about this error, try `thrust --explain E0101`.
```

`thrust --explain E0101` prints the explanation of a code, with an example and its fix. The pages below give the same explanations, by category: the first two digits of a code are its category.

| Codes | Category |
| --- | --- |
| E01xx, W01xx | [Preprocessor and literals](errors/preprocessor) |
| E02xx | [Syntax and blocks](errors/syntax) |
| E03xx | [Definitions and names](errors/names) |
| E04xx | [Stack and types](errors/stack) |
| E05xx, W05xx | [Memory and aggregates](errors/memory) |
| E06xx, W06xx | [Enums](errors/enums) |
| E07xx | [Operators and function pointers](errors/operators) |
| E08xx, W08xx | [Compile time](errors/compile-time) |
| E09xx | [Program and targets](errors/program) |
| E10xx | [Generics](errors/generics) |

The form of the diagnostics, their order, their colors and `--error-limit` are described in [Command line](cli#errors-and-warnings).
