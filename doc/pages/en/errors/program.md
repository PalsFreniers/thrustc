# Program and targets

The errors of the program as a whole: its entry function, `init`, and what the target allows, see [Macros, constants and functions](definitions) and [Command line](cli).

## E0901: no entry function

The program starts with the function `main`, or the one named with `-e <name>`. No function of that name is defined.

```thrust
fn start -> int as 0 end
```

Define it, or name the entry function with `-e`:

```thrust
fn main -> int as 0 end
```

## E0902: invalid entry function

The entry function takes no arguments and returns an `int`, the exit status of the program. The command line is read with `#v`, and the environment with `#e`.

```thrust
fn main as end
```

Give it the signature `fn main -> int as`:

```thrust
fn main -> int as 0 end
```

## E0903: invalid function of atinit or atexit

`#pragma atinit` and `#pragma atexit` register a function that runs before the entry function or when the program ends. It takes no arguments and returns nothing, and the name is that of a function.

```thrust
fn setup -> int as 0 end
#pragma atinit setup
fn main -> int as 0 end
```

Give it the signature `fn setup as`:

```thrust
fn setup as end
#pragma atinit setup
fn main -> int as 0 end
```

## E0904: system call outside of Linux

The `call0` to `call6` intrinsics make Linux system calls. Other targets have other systems, reached through their functions declared with `extern`.

```thrust
// thrust --target elf-x64
fn main -> int as 60 0 call1 _ 0 end
```

Remove the system call, or compile for a Linux target:

```thrust
// thrust --target elf-x64
fn main -> int as 0 end
```

## E0905: function registered twice

A function is registered once with `#pragma atinit`, and once with `#pragma atexit`: it runs once.

```thrust
fn close as end
#pragma atexit close
#pragma atexit close
fn main -> int as 0 end
```

Remove one of the pragmas:

```thrust
fn close as end
#pragma atexit close
fn main -> int as 0 end
```

## E0906: kept name that is no function

`#pragma keep` keeps a function, by the name that a call would use at that place.

```thrust
const LIMIT 10 end
#pragma keep LIMIT
fn main -> int as 0 end
```

Name a function:

```thrust
fn limit -> int as 10 end
#pragma keep limit
fn main -> int as 0 end
```
