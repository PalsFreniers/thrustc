# Preprocessor

Directives start a line with `#` and run while the file is read.

## Conditions

```text
#if <expression>
#elif <expression>
#ifdef <name>    #ifndef <name>
#elifdef <name>  #elifndef <name>
#else
#end
```

`#if` evaluates a compile time expression. `#ifdef` tests whether a name is defined: a name given with `-D`, a constant, a function, a macro, a binding, an enumerator and so on. `#error "message"` stops the compilation and `#warning "message"` prints a warning.

@example preprocessor

## Predefined names

| Name | Value |
| --- | --- |
| `ARCH` | The architecture: `"x64"`, `"x86"`, `"aarch64"`, `"riscv64"`… |
| `OS` | The system: `"linux"`, `"macos"`, `"windows"`… |
| `TARGET` | The name of the target, for example `"linux-x64"`. |
| `BITS` | 32 or 64. |
| `LIBRARY`, `SHARED` | Whether a library is built. |
| `LIBC` | `true` on targets other than Linux. |
| `ENTRY` | The name of the entry function. |
| `OPTIMIZE` | The level, for example `"O2"`. |
| `DEBUG` | Whether `-debug` is given. |
| `CROSS` | Whether the target is not the machine running the compiler. |
| `VERSION_MAJOR`, `VERSION_MINOR`, `VERSION_PATCH` | The version of the compiler. |

## Pragmas

A pragma applies to the declaration that follows it.

| Pragma | Effect |
| --- | --- |
| `#pragma deprecated "message"` | Using the function, macro or constant prints a warning. |
| `#pragma inline`, `#pragma noinline` | Always or never inline the function. |
| `#pragma export "symbol"` | Exports the function under that symbol. |
| `#pragma internal` | Does not export the function from a library. |
| `#pragma pack [N]` | Packs the next struct or union. |
| `#pragma link_arg "argument"` | Gives an argument to the linker. |
| `#pragma entry <name>` | Chooses the entry function, unless `-e` is given. |
| `#pragma expansion_limit N` | Changes the limit of expansions for the current file. |
| `#pragma multiple` | Lets the current file be included several times. |

@example pragmas
