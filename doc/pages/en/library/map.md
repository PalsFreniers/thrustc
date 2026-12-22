# map

`addin "std/map"` gives `std::map::Map[K,V]`, values of a type `V` found by their keys of a type `K`, on the heap or in an arena. Its methods take it by pointer, `addrof m :get`, and it keeps its keys in the order they came.

@example word_count

| Word | Stack | Effect |
| --- | --- | --- |
| `map::new[K,V]` | `-> Map[K,V]` | An empty map on the heap; it takes memory when it grows. |
| `map::new_in[K,V]` | `ptr mem::Arena pool -> Map[K,V]` | An empty map in an arena: its memory goes with the arena. |
| `:insert` | `K key V value ptr Map[K,V] -> Option[V]` | Gives `key` the value `value`, and gives the value that it had, `none` for a new key. |
| `:get` | `K key ptr Map[K,V] -> Option[V]` | The value of `key`. |
| `:get_ptr` | `K key ptr Map[K,V] -> Option[ptr V]` | The address of the value of `key`, to change it in place. |
| `at m key end` | `-> ptr V` | The address of the value of `key`, to read it with `,` or write it with `.`; a key that is not there stops the program with `std::map::Map at: the key is not in the map` and the code 101. `m` is a `Map[K,V]` or a `ptr Map[K,V]`. |
| `:remove` | `K key ptr Map[K,V] -> Option[V]` | Removes `key` and gives its value. |
| `:contains` | `K key ptr Map[K,V] -> bool` | Whether `key` is there. |
| `:len` | `ptr Map[K,V] -> uint` | The number of keys. |
| `:keys` | `ptr Map[K,V] -> array K` | The keys, in their order. |
| `:values` | `ptr Map[K,V] -> array V` | The values, in the order of the keys. |
| `:clear` | `ptr Map[K,V]` | Empties the map and keeps its memory. |
| `:free` | `ptr Map[K,V]` | Gives back its memory of the heap, and empties it; the memory of an arena goes with the arena. What the values point to is not freed. |

A new key goes last, and a new value for a key leaves it in its place. `:remove` puts the last key in the place of the one removed, so the order changes then. The addresses and the views are valid until the map changes. All the operations on one key take the same time on average, whatever the size of the map.

Memory that the system refuses stops the program with `std::map: the system refused memory`. Nothing keeps a copy of a map from using its memory after a `:free`: one map is used through one binding.

## Keys

A key is an integer, a `bool`, a `str`, or any type with a method `:hash` and an operator `=`, see [hash](library/hash):

@example map_keys

The bytes of a `str` key are copied in the memory of the map, so the string can change or go afterwards. A `str` value is not copied: its bytes must live as long as the map uses them.
