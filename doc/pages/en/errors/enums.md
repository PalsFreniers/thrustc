# Enums

The errors of enums and flags, see [Enums](enums).

## E0601: invalid enum type

An enum is written `enum <integer type> <name> ... end`. Its type is an integer type, or `any` for `uint`.

```thrust
enum float64 Level LOW HIGH end
fn main -> int as 0 end
```

Use an integer type:

```thrust
enum uint8 Level LOW HIGH end
fn main -> int as 0 end
```

## E0602: invalid enumerator name

The enumerators are names, each one optionally followed by `const <value> end`.

```thrust
enum uint8 Color RED 42 end
fn main -> int as 0 end
```

Name the enumerator, and give its value with `const`:

```thrust
enum uint8 Color RED ANSWER const 42 end end
fn main -> int as 0 end
```

## E0603: enumerator declared twice

The enumerators of an enum each have their own name. Two enumerators can have the same value.

```thrust
enum uint8 Color RED RED end
fn main -> int as 0 end
```

Rename one of them:

```thrust
enum uint8 Color RED GREEN end
fn main -> int as 0 end
```

## E0604: no value left

Every value of the integer type of the enum is taken: an enum of flags in a `uint8` has 8 of them.

```thrust
enum flag uint8 Bit A B C D E F G H I end
fn main -> int as 0 end
```

Use a wider integer type:

```thrust
enum flag uint16 Bit A B C D E F G H I end
fn main -> int as 0 end
```

## E0605: empty enum

An enum has at least one enumerator.

```thrust
enum uint8 Empty end
fn main -> int as 0 end
```

List its enumerators:

```thrust
enum uint8 Answer NO YES end
fn main -> int as 0 end
```

## E0606: invalid enumerator value

The value of an enumerator is an integer known while compiling, that fits the integer type of the enum.

```thrust
enum uint8 Level LOW HIGH const 300 end end
fn main -> int as 0 end
```

Use a value that fits, or a wider type:

```thrust
enum uint16 Level LOW HIGH const 300 end end
fn main -> int as 0 end
```

## E0607: flag that is not a power of two

Each flag is one bit, so its value is a power of two. Combinations of flags go in constants.

```thrust
enum flag uint8 Mode READ WRITE BOTH const 3 end end
fn main -> int as 0 end
```

Combine the flags in a `const`:

```thrust
enum flag uint8 Mode READ WRITE end
const BOTH Mode::READ Mode::WRITE | end
fn main -> int as 0 end
```

## E0608: unknown enumerator

The enum has no enumerator of this name. The compiler suggests the closest one.

```thrust
enum uint8 Color RED GREEN end
fn main -> int as Color::GREN _ 0 end
```

Fix the name:

```thrust
enum uint8 Color RED GREEN end
fn main -> int as Color::GREEN _ 0 end
```

## W0601: signed flags

Flags are bits, so the integer type of a flag enum is unsigned. A signed type is replaced by the unsigned type of the same width.

```thrust
enum flag int8 Mode READ WRITE end
fn main -> int as 0 end
```

Use an unsigned type:

```thrust
enum flag uint8 Mode READ WRITE end
fn main -> int as 0 end
```
