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
| `#pragma atinit <name> [priority]`, `#pragma atexit …` | Runs a function at the start or at the exit, wherever it is written, see below. |
| `#pragma keep <name>` | Keeps a function that nothing calls in the program, wherever it is written, see below. |
| `#pragma caller_place` | The last parameter of the function, a `str`, is not pushed by the callers: the compiler gives the place of each call, `<file>:<line>:<column>`, as `unwrap` does. Its address cannot be taken. |
| `#pragma noreturn` | The function, or the `extern`, never returns: after a call to it, the branch takes any stack, as after `ret`. `os::exit` and `check::fail` have it. |

@example pragmas

## Start and exit

`#pragma atinit <function> [priority]` runs a function before the entry function, and `#pragma atexit <function> [priority]` runs one when the program ends: when the entry function returns, or when the program calls `thrust::fini`.

@example atexit

- The pragma can be anywhere, even before the function. Its name is found as a call at that place would find it: a `private` function of the namespace works, and a generic function takes its types, such as `flush[int]`.
- The function has the signature `fn <name> as`, and is registered once by each pragma.
- The priority is a number or an integer constant from 0 to 65535, and 65535 without one. The functions of `atinit` run from the lowest priority to the highest, those of `atexit` from the highest to the lowest. For the same priority, `atinit` follows the order of the pragmas and `atexit` the reverse order, as in C with `__attribute__((constructor))` and `destructor`.
- Each function of `atexit` runs once, even when `thrust::fini` is called again, for example by one of them. A program that stops on an error, such as `unwrap` on a `none` or a failed `assert`, does not run them.
- The functions go in the tables `.init_array` and `.fini_array` of the program. A Linux executable runs them as the C library does, with the constructors and destructors of the C objects given to the linker. In a library, the program that loads it runs them, and `thrust::fini` runs those of the library.

## Unused functions

An executable holds the functions that it reaches: from the entry function, the functions of `#pragma atinit` and `#pragma atexit`, the exported functions and those of `#pragma keep`, through the calls, the `addrof` and the methods that the models take. The others are checked, as every function is, but they are left out of the program, at every level of optimization: a program that uses one function of a file of the standard library does not carry the others. A library holds its public functions, those that are not `private`, and what they reach.

A function of the program itself that nothing reaches gives the warning [W0302](errors/names), but not a method or an operator, which a model or the syntax may want, an instance of a generic, nor a function of the standard library or of a dependency. `thrust test` does not give it, nor a file without the entry function, such as one that another file includes.

`#pragma keep <function>` keeps a function that only an `asm` block or another program calls, by its symbol. As `atinit`, it can be anywhere, its name is found as a call at that place would find it, a method is written `Point:show` and a generic takes its types, `max[int]`. A name that is no function gives [E0906](errors/program).
