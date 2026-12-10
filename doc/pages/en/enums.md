# Enums

## Enums

```text
enum <integer type> <name> <enumerator> [const <value> end] … end
```

An enum is a distinct integer type, its enumerators are its values, written `Name::ENUMERATOR`. The type can be any integer type, and `any` means `uint`. Enumerators count from 0. One with an explicit value restarts the count after it, and an automatic value that is already taken is skipped, going around the range of the type. An explicit value out of the range is an error.

Two values of the same enum compare. Arithmetic needs a cast to the integer type. `sizeof` is the size of the integer type.

@example enums

An `alias` of an enum has the same enumerators. A `type` of an enum is another enum: its enumerators have the new type, and they do not compare with those of the original.

## Flags

```text
enum flag <integer type> <name> … end
```

The enumerators of a flag enum are powers of two: 1, 2, 4 and so on, after the previous value. An explicit value must be a power of two, combinations go in constants. A signed type is used as the unsigned type of the same width, with a warning. On flags, `+` adds a flag, `-` removes one, and `& | ^ ~` combine them.

@example flags

Enumerators are constants: they work in `const`, `static_assert`, `#if` and `#ifdef`.
