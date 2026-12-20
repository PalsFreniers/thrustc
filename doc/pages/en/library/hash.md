# hash

`addin "std/hash"` gives the hashes of the keys of a [map](library/map) and of a [set](library/set), which include it. A type is a key when it has an operator `=` and a method `:hash`, which gives its members to a `hash::Hasher`:

```text
fn Point:hash ptr hash::Hasher h Point self as h self.x :hash h self.y :hash end
```

Two values that are equal with `=` must give the same bytes to the hasher. The integers, `bool` and `str` have their `:hash`.

| Word | Stack | Effect |
| --- | --- | --- |
| `:hash` | `ptr hash::Hasher h T self` | Gives the value to `h`. |
| `hash::new` | `-> hash::Hasher` | A hasher with the seed of the program. |
| `:write_u8` | `uint8 byte ptr hash::Hasher` | Adds a byte. |
| `:write_u64` | `uint64 value ptr hash::Hasher` | Adds the 8 bytes of `value`, the lowest first. |
| `:write` | `str text ptr hash::Hasher` | Adds the bytes of `text`, without a mark at their end. |
| `:finish` | `ptr hash::Hasher -> uint64` | The hash of what was written; the hasher can go on after it. |

The hasher is SipHash-1-3. Its seed is drawn by the program at its first hash, with `getrandom`, so that nobody can prepare keys that all fall together and make a map slow. A system that gives no random bytes gets a seed from its clock and the address of the stack, which can be guessed. A hash therefore changes from one run to the next: do not write it in a file.
