# time

`addin "std/time"` gives durations, the clocks of the system, and dates in UTC. Its words are in `std::time`. A duration, an instant of the clock and a moment of the calendar have their own types, so that they cannot be mixed.

@example time

## Durations

A `time::Duration` is a number of nanoseconds, negative or not, up to about 292 years.

| Word | Stack | Effect |
| --- | --- | --- |
| `time::nanoseconds`, `microseconds`, `milliseconds`, `seconds`, `minutes`, `hours` | `int64 n -> Duration` | The duration of `n` units. |
| `:as_nanoseconds`, `:as_microseconds`, `:as_milliseconds`, `:as_seconds`, `:as_minutes`, `:as_hours` | `Duration -> int64` | The whole units in the duration; the rest is lost. |
| `time::sleep` | `Duration length ->` | Stops the program for `length`, even when signals come meanwhile. A negative duration does nothing. |

`+`, `-` and the comparisons work on two durations, `*` and `/` on a duration and an `int64`. A result past the longest duration stops the program with `std::time::Duration: the duration is out of range` and the code 101.

On 32 bits targets a literal is not an `int64`: `5 @int64 time::seconds` works on all of them.

## Clocks

| Word | Stack | Effect |
| --- | --- | --- |
| `time::instant` | `-> Instant` | Now, on a clock that only goes forward, to measure durations. Its value has no other meaning. |
| `:elapsed` | `Instant -> Duration` | The time since the instant. |
| `time::now` | `-> Time` | Now, on the clock of the system, which its user can change. |

A `time::Time` has the members `seconds`, an `int64` since 1970-01-01T00:00:00Z, and `nanoseconds`, a `uint32` that comes after them, also before 1970. On both types, `-` gives the `Duration` between two values, `+` and `-` move a value by a `Duration`, and the comparisons work.

## Dates

A `time::Date` has the members `year`, `month` (from 1 to 12), `day`, `hour`, `minute`, `second`, all `int`, and `nanoseconds`. It is in UTC: there are no time zones, and no leap seconds.

| Word | Stack | Effect |
| --- | --- | --- |
| `:date` | `Time -> Option[Date]` | The date of a moment, `none` out of the years 0 to 9999. |
| `:time` | `Date -> Option[Time]` | The moment of a date, `none` when a member is out of its range, such as the 30th of February. |
| `time::format` | `Time moment array uint8 buffer -> str` | Writes `2026-12-20T18:50:03Z` in `buffer`, without the nanoseconds: 20 bytes, or the first ones when `buffer` is shorter. A moment out of the years 0 to 9999 stops the program. |
| `time::parse` | `str text -> Option[Time]` | The moment of a text in ISO 8601. |

`time::parse` reads the form that `time::format` writes, with a fraction of a second (`18:50:03.25Z`, the digits past the ninth are lost) and an offset in place of `Z` (`18:50:03+01:00`). Any other text is `none`: without `Z` nor offset, with a date that does not exist, or with the second 60.
