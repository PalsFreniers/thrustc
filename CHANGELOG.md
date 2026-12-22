# Changes

## Unreleased

- A value on the stack is one cell, whatever its type: a struct, a `str`, an `array` or a value of a model moves whole with `dup`, `<>`, `_` and the other words of the stack. **This changes existing programs:**
  - `flatout` replaces a struct by its members, a `str` or an `array` by its length and its address: `"hello" flatout`.
  - A cast makes a struct from its members: `3 4 @Vec`, `n p @str`, `n p @array(int)`. Only `let`, `peek`, `ret` and the `end` of a function do it themselves: the arguments of functions and operators, `.` and the receivers of methods need the cast.
  - Both go one level down: `1 2 @Point 3 4 @Point @Line`.
  - `fn Vec -> int end` and `fn int int -> int end` are different types. The functions of C are called as before.
  - `at` refuses a struct that only ends like an array, and an operator no longer reaches the last members of two structs.
- `elf-avr` builds programs with models and function pointers at `-O0`. `mcu-x86` stops with a message instead of a crash of c3c.
- `operator at` gives a meaning to `at <container> <index> … end` for the types of a program.
- `operator[T]` declares a generic operator, whose types are found from its operands.
- `at` works on `std::list::List` and `std::map::Map`: `at l 3 end` and `at m "key" end` push the address of the element or of the value.
- `io::printf` and `io::eprintf` are no longer in `std/io`: write `addin "std/io/printf"` to use them. They bring `std/fmt/format`, which a program that only prints no longer compiles, so it is smaller and builds faster.
