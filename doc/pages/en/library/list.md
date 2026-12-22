# list

`addin "std/list"` gives `std::list::List[T]`, elements of a type `T` one after the other that grow as they are added, on the heap or in an arena. Its methods take it by pointer, `addrof l :push`.

@example lists

## Making and freeing

| Word | Stack | Effect |
| --- | --- | --- |
| `list::new[T]` | `-> List[T]` | An empty list on the heap; it takes memory when it grows. |
| `list::new_in[T]` | `ptr mem::Arena pool -> List[T]` | An empty list in an arena: its memory goes with the arena. |
| `:free` | `ptr List[T]` | Gives back its memory of the heap, and empties it; the memory of an arena goes with the arena. What the elements point to is not freed. |

A `List[T]` has the fields `data`, `len`, `capacity` and `pool`, as a `str::String`. The capacity doubles when it is too small, 4 elements at least. Memory that the system refuses stops the program with `std::list::List: the system refused memory`. Nothing keeps a copy of a list from using its memory after a `:free`: one list is used through one binding.

## Elements

| Word | Stack | Effect |
| --- | --- | --- |
| `:len` | `ptr List[T] -> uint` | The number of elements. |
| `:view` | `ptr List[T] -> array T` | The elements as a view, valid until the list grows or is freed. |
| `:get` | `uint i ptr List[T] -> T` | Element `i`. |
| `:try_get` | `uint i ptr List[T] -> Option[T]` | Element `i`, `none` out of the list. |
| `at l i end` | `-> ptr T` | The address of element `i`, to read it with `,` or write it with `.`, valid until the list grows or is freed. `l` is a `List[T]` or a `ptr List[T]`. |
| `:set` | `T value uint i ptr List[T]` | Replaces element `i`. |
| `:push` | `T value ptr List[T]` | Adds `value` at the end. |
| `:pop` | `ptr List[T] -> Option[T]` | Removes the last element and gives it, `none` when the list is empty. |
| `:insert` | `uint i T value ptr List[T]` | Puts `value` at `i`, before the elements there; `i` can be the length. |
| `:remove` | `uint i ptr List[T] -> T` | Removes element `i` and gives it. |
| `:remove_range` | `uint first uint last ptr List[T]` | Removes the elements from `first` to `last`, `last` excluded. |
| `:extend` | `array T values ptr List[T]` | Adds the elements of `values` at the end. |
| `:clear` | `ptr List[T]` | Empties the list and keeps its memory. |
| `:reserve` | `uint extra ptr List[T]` | Room for `extra` more elements. |
| `:truncate` | `uint size ptr List[T]` | Keeps the first `size` elements; a longer `size` changes nothing. |
| `:swap` | `uint i uint j ptr List[T]` | Exchanges elements `i` and `j`. |
| `:reverse` | `ptr List[T]` | The elements in the other order. |

An index out of the list stops the program with the name of the method, or `std::list::List at`, such as `std::list::List:get: the index is out of the list`, and the code 101; `:try_get` and `:pop` give `none` instead.

## Searching and sorting

| Word | Stack | Effect |
| --- | --- | --- |
| `:find` | `T value ptr List[T] -> Option[ptr T]` | The first element equal to `value`, to read or change it. |
| `:contains` | `T value ptr List[T] -> bool` | Whether an element is equal to `value`. |
| `:sort_by` | `fn T T -> bool end before ptr List[T]` | Sorts the list with `before`, true when its first element comes before its second. |

`:find` and `:contains` compare with `=`: on a type that does not compare, such as a struct, they are an error where they are used. The sort is stable, equal elements keep their order: it merges runs, in memory of the heap for as many elements as the list, given back at the end.
