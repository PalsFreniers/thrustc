# math

`addin "std/math"` gives computations. Its words are in `std::math`.

@example math_integers

## Integers

These functions work on every integer type, written between brackets: `12 18 math::gcd[int]`. A result that does not fit in the type, or that does not exist, is `none`.

| Word | Stack | Effect |
| --- | --- | --- |
| `math::checked_add[T]`, `checked_sub[T]`, `checked_mul[T]` | `T a T b -> Option[T]` | The sum, the difference and the product. The operators `+`, `-` and `*` wrap around instead. |
| `math::abs[T]` | `T a -> Option[T]` | The absolute value: `none` for the smallest value of a signed type. |
| `math::sign[T]` | `T a -> int` | -1, 0 or 1. |
| `math::gcd[T]` | `T a T b -> Option[T]` | The greatest common divisor, never negative; 0 for 0 and 0. |
| `math::lcm[T]` | `T a T b -> Option[T]` | The least common multiple, never negative; 0 when a value is 0. |
| `math::pow[T]` | `T base uint exponent -> Option[T]` | The power, 1 for the exponent 0. |
| `math::isqrt[T]` | `T a -> Option[T]` | The square root rounded down, `none` for a negative value. |
| `math::min_of[T]`, `math::max_of[T]` | `-> T` | The smallest and the largest value of the type. |
| `math::clamp[T]` | `T value T low T high -> T` | `value`, or the nearest bound when it is outside. It also works on floats, where NaN stays NaN. A `low` after `high` stops the program. |

## Bits

| Word | Stack | Effect |
| --- | --- | --- |
| `math::count_ones[T]` | `T a -> int` | The number of bits that are 1. |
| `math::leading_zeros[T]` | `T a -> int` | The number of 0 before the first 1, from the highest bit. For 0, the number of bits of the type. |
| `math::trailing_zeros[T]` | `T a -> int` | The same, from the lowest bit. |
| `math::rotate_left[T]`, `math::rotate_right[T]` | `T a int count -> T` | Moves the bits by `count` places; those that leave come back at the other end. A negative `count` goes the other way. |
| `math::swap_bytes[T]` | `T a -> T` | The bytes in the other order. |
| `math::next_power_of_two[T]` | `T a -> Option[T]` | The smallest power of two that is at least `a`. |
