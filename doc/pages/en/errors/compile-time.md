# Compile time

The errors of the expressions evaluated while compiling: constants, `static_assert`, `istype` and `offset`, see [Compile time](compile-time).

## E0801: compile time expression without one value

A compile time expression, such as the value of a `const`, leaves exactly one value on its stack at its `end`.

```thrust
const PAIR 1 2 end
fn main -> int as 0 end
```

Combine the values into one:

```thrust
const SUM 1 2 + end
fn main -> int as 0 end
```

## E0802: word not available at compile time

A compile time expression uses literals, constants, enumerators, the stack words, the operators, casts, `sizeof`, `alignof`, `offsetof`, `istype`, `offset` and `reset`. Functions, memory and the other intrinsics only exist when the program runs.

```thrust
fn answer -> int as 42 end
const ANSWER answer end
fn main -> int as 0 end
```

Write the value with what a compile time expression accepts:

```thrust
const ANSWER 42 end
fn main -> int as 0 end
```

## E0803: invalid offset step

`offset` pushes the current offset, then moves it by the step below it: a known `int`. `reset` pushes it and sets it back to 0.

```thrust
const FIRST true offset end
fn main -> int as 0 end
```

Give an integer step:

```thrust
const FIRST 8 offset end
fn main -> int as 0 end
```

## E0804: assertion that is not a bool

The condition of `static_assert` is a `bool` known while compiling.

```thrust
static_assert "not empty" 4 end
fn main -> int as 0 end
```

Compare the value:

```thrust
static_assert "not empty" 4 0 > end
fn main -> int as 0 end
```

## E0805: failed assertion

The condition of `static_assert` is `false`: the compilation stops with its message.

```thrust
const LIMIT 10 end
static_assert "LIMIT is at most 8" LIMIT 8 <= end
fn main -> int as 0 end
```

Change the code so that the condition holds:

```thrust
const LIMIT 8 end
static_assert "LIMIT is at most 8" LIMIT 8 <= end
fn main -> int as 0 end
```

## E0806: offset in a deferred assertion

An assertion that asks the type of an `any` binding is checked when the function is compiled, after the other compile time expressions. `offset` and `reset` would not give the same values then.

```thrust
fn main -> int as
  1 let any v in static_assert "int" 8 offset _ istype v int end end
  0
end
```

Keep `offset` and `reset` out of that assertion:

```thrust
fn main -> int as
  1 let any v in static_assert "int" istype v int end end
  0
end
```

## E0807: name without a type

`istype` asks about the type of a constant, an `alloc`, a parameter or a binding. Intrinsics, functions and macros have no type.

```thrust
static_assert "int" istype dup int end
fn main -> int as 0 end
```

Ask about a name that has a type:

```thrust
const LIMIT 10 end
static_assert "int" istype LIMIT int end
fn main -> int as 0 end
```

## E0808: type only known later

The type of an `any` binding is known when the function is compiled. Only `static_assert` and the code of the function can ask for it, not the other compile time expressions such as the size of an `alloc`.

```thrust
fn main -> int as
  1 let any v in alloc int buffer istype v int @int 1 + end end
  0
end
```

Ask in the code, with a branch:

```thrust
fn main -> int as
  1 let any v in if istype v int go alloc int buffer 2 end end end
  0
end
```

## E0809: division by zero

The divisor of `/` or `%` is 0 in a compile time expression.

```thrust
const PARTS 0 end
const SIZE 64 PARTS / end
fn main -> int as 0 end
```

Use a divisor that is not 0:

```thrust
const PARTS 4 end
const SIZE 64 PARTS / end
fn main -> int as 0 end
```

## E0810: assert without a bool

The block of an `assert` leaves one `bool` above the values it starts from, the condition of the test. It leaves another type, several values or none, or takes values from below it.

```thrust
// thrust --tests
test "sum" assert "1 plus 2" 1 2 + end end
```

Compare the value to get a `bool`:

```thrust
// thrust --tests
test "sum" assert "1 plus 2 is 3" 1 2 + 3 = end end
```

## W0801: different names of the same type

`istype` compares the types themselves: an `alias` is another name for the same type, so `istype` gives `true` for both names. Use `type` to make a distinct type.

```thrust
alias int as Count
const N 3 end
static_assert "count" istype N Count end
fn main -> int as 0 end
```

Ask about the type itself, or make `Count` a distinct type with `type`:

```thrust
alias int as Count
const N 3 end
static_assert "count" istype N int end
fn main -> int as 0 end
```
