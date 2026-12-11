# Assembly

## In a function

```text
asm <type> <name>[:<register>] … [-> <type> [<name>][:<register>] …] [uses <register> …] as "<line>" … end
```

An `asm` block in a function runs lines of assembly. It takes its values from the stack, like a function, and leaves its results there. In the text, `{name}` is the register of a value, and a result without a name is `ret`. `{{` and `}}` are braces.

@example assembly

- A value is an integer, a `bool` or a pointer, in a register that the compiler chooses, or the one written after `:`, such as `int n:rax`.
- The block is never removed nor moved by the optimiser. It may change the memory and the flags; `uses` lists the other registers that it changes, such as `uses rcx r11`. `uses` is a keyword only there: elsewhere, it is a name like any other.
- On x86, the text uses the syntax of nasm: Intel without prefixes, `mov rax, rdi`. The other architectures have only one syntax.
- The assembly is checked by LLVM, when the program is built: a wrong instruction or register is reported then.

## Outside of a function

`asm "<line>" … end` outside of a function gives lines to the assembly of the program, such as a function in assembly, declared with `extern` to be called. Its lines take no values.
