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

## Floats

@example math_floats

These functions work on `float64`; a `float32` converts by itself, and `@float32` converts the result back. A result that does not exist is NaN, and nothing stops: `-1.0 math::sqrt` is NaN. The same values give the same bits on the five Linux targets.

| Word | Stack | Effect |
| --- | --- | --- |
| `math::PI`, `math::E` | `-> float64` | The constants. |
| `math::sqrt` | `float64 x -> float64` | The square root, the nearest float to the exact one. |
| `math::fabs` | `float64 x -> float64` | The absolute value. `math::abs[T]` is for integers. |
| `math::trunc`, `math::floor`, `math::ceil` | `float64 x -> float64` | The whole number next to `x`: toward zero, below, above. |
| `math::round`, `math::round_even` | `float64 x -> float64` | The nearest whole number. Between two, `round` goes away from zero and `round_even` takes the even one: 2.5 gives 3 and 2. |
| `math::fmod` | `float64 x float64 y -> float64` | The remainder of `x` by `y`, exact, with the sign of `x`. |
| `math::copy_sign` | `float64 x float64 from -> float64` | `x` with the sign of `from`, also the one of a zero. |
| `math::is_nan`, `math::is_inf` | `float64 x -> bool` | Whether `x` is NaN, or one of the two infinities. |
| `math::lerp` | `float64 a float64 b float64 t -> float64` | The value on the way from `a`, for `t` 0, to `b`, for `t` 1. |
| `math::to_radians`, `math::to_degrees` | `float64 x -> float64` | Converts an angle. |

## Exponentials, angles and powers

@example math_functions

These functions also work on `float64`, with the same bits on the five Linux targets. Their results are less than one unit of the last digit away from the exact ones: at most 0.91, on 200000 values for each function. Out of their domain they give NaN or an infinity, as in C: `-1.0 math::log` is NaN and `0.0 math::log` is `-inf`.

| Word | Stack | Effect |
| --- | --- | --- |
| `math::exp`, `math::log` | `float64 x -> float64` | `E` to the power `x`, and the natural logarithm, of base `E`. |
| `math::log2`, `math::log10` | `float64 x -> float64` | The logarithms of base 2 and 10. |
| `math::expm1`, `math::log1p` | `float64 x -> float64` | `exp(x) - 1` and `log(1 + x)`, which keep all their digits when `x` is near 0. |
| `math::powf` | `float64 x float64 y -> float64` | `x` to the power `y`. `math::pow[T]` is for integers. |
| `math::cbrt` | `float64 x -> float64` | The cube root, also of a negative number. |
| `math::hypot` | `float64 x float64 y -> float64` | `sqrt(x * x + y * y)`, where the squares cannot be too large. |
| `math::sin`, `math::cos`, `math::tan` | `float64 x -> float64` | Of an angle in radians, as precise for a very large one. |
| `math::asin`, `math::acos`, `math::atan` | `float64 x -> float64` | The angle that has this sine, cosine or tangent. |
| `math::atan2` | `float64 y float64 x -> float64` | The angle of the point `x`, `y`, from `-PI` to `PI`. `y` comes first, as in C. |
| `math::sinh`, `math::cosh`, `math::tanh` | `float64 x -> float64` | The hyperbolic functions. |
| `math::asinh`, `math::acosh`, `math::atanh` | `float64 x -> float64` | Their inverses. |

## Random numbers

@example math_random

`math::random` makes a `math::Random` from a seed: the same seed gives the same numbers, on every target. These numbers can be guessed: for keys and passwords, use `os::random` of [os](library/os), which can also give a seed.

| Word | Stack | Effect |
| --- | --- | --- |
| `math::random` | `uint64 seed -> math::Random` | A generator, xoshiro256**. |
| `:between` | `int64 low int64 high ptr math::Random -> int64` | A number from `low` to `high`, both included. `low` after `high` stops the program. |
| `:below` | `uint count ptr math::Random -> uint` | A number from 0 to `count`, `count` excluded: an index. 0 stops the program. |
| `:float` | `ptr math::Random -> float64` | A float from 0 to 1, 1 excluded. |
| `:bits` | `ptr math::Random -> uint64` | 64 random bits. |
| `math::shuffle[T]` | `array T values ptr math::Random source ->` | Puts the elements in a random order. |

Each result of `:between` and `:below` is as likely as the others.
