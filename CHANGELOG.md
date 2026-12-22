# Changes

## Unreleased

- `operator at` gives a meaning to `at <container> <index> … end` for the types of a program.
- `operator[T]` declares a generic operator, whose types are found from its operands.
- `at` works on `std::list::List` and `std::map::Map`: `at l 3 end` and `at m "key" end` push the address of the element or of the value.
- `io::printf` and `io::eprintf` are no longer in `std/io`: write `addin "std/io/printf"` to use them. They bring `std/fmt/format`, which a program that only prints no longer compiles, so it is smaller and builds faster.
