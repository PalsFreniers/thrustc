# set

`addin "std/set"` gives `std::set::Set[T]`, elements of a type `T` that are there once, on the heap or in an arena. Its methods take it by pointer, `addrof s :insert`. Its elements are like the keys of a [map](library/map): the same types, the same order, and a copy of the bytes of a `str`.

@example sets

| Word | Stack | Effect |
| --- | --- | --- |
| `set::new[T]` | `-> Set[T]` | An empty set on the heap; it takes memory when it grows. |
| `set::new_in[T]` | `ptr mem::Arena pool -> Set[T]` | An empty set in an arena: its memory goes with the arena. |
| `:insert` | `T value ptr Set[T] -> bool` | Adds `value`, at the end: `true` when it was not there. |
| `:remove` | `T value ptr Set[T] -> bool` | Removes `value`: `true` when it was there. The last element takes its place. |
| `:contains` | `T value ptr Set[T] -> bool` | Whether `value` is there. |
| `:len` | `ptr Set[T] -> uint` | The number of elements. |
| `:view` | `ptr Set[T] -> array T` | The elements in their order, valid until the set changes. |
| `:clear` | `ptr Set[T]` | Empties the set and keeps its memory. |
| `:free` | `ptr Set[T]` | Gives back its memory of the heap, and empties it; the memory of an arena goes with the arena. |

## Two sets

These words change the set on top of the stack and only read the other: `addrof b addrof a :union` adds the elements of `b` to `a`.

| Word | Stack | Effect |
| --- | --- | --- |
| `:union` | `ptr Set[T] other ptr Set[T]` | Adds the elements of `other`. |
| `:intersect` | `ptr Set[T] other ptr Set[T]` | Keeps only the elements that are also in `other`. |
| `:difference` | `ptr Set[T] other ptr Set[T]` | Removes the elements that are in `other`. |
| `:is_subset` | `ptr Set[T] other ptr Set[T] -> bool` | Whether all the elements are in `other`; both sets stay as they are. |
