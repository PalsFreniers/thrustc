# Changes

## Unreleased

- `io::printf` and `io::eprintf` are no longer in `std/io`: write `addin "std/io/printf"` to use them. They bring `std/fmt/format`, which a program that only prints no longer compiles, so it is smaller and builds faster.
