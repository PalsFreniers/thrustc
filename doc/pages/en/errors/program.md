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

The entry function takes no arguments and returns an `int`, the exit status of the program. The command line is read with `#c` and `#v`.

```thrust
fn main as end
```

Give it the signature `fn main -> int as`:

```thrust
fn main -> int as 0 end
```

## E0903: invalid init function

A function named `init` runs before the entry function. It takes no arguments and returns nothing.

```thrust
fn init -> int as 0 end
fn main -> int as 0 end
```

Give it the signature `fn init as`:

```thrust
fn init as end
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
