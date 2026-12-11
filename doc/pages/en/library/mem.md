# mem

`addin "std/mem"` gives dynamic memory, on Linux: the memory comes from pages that the program asks the system for. Every allocation is aligned on 16 bytes, and gives `null` (or an empty view) when the system refuses memory. Paired with [`defer`](control-flow), the memory is freed where it is taken:

@example dynamic_memory

The heap holds the values that are freed one by one. A freed block merges with the free blocks around it, and a block larger than 256 KiB has pages of its own, given back to the system when it is freed.

| Word | Stack | Effect |
| --- | --- | --- |
| `std::mem::new[T]` | `-> ptr T` | A `T` filled with zeros. |
| `std::mem::array[T]` | `uint count -> array T` | `count` elements filled with zeros. |
| `std::mem::free[T]` | `ptr T ->` | Frees a value of `new`. |
| `std::mem::free_array[T]` | `array T ->` | Frees the elements of `array`. |
| `std::mem::allocate` | `uint size -> ptr` | `size` bytes, not initialised. |
| `std::mem::resize` | `ptr address uint size -> ptr` | The memory of `address` with `size` bytes, moved when it grows, its bytes kept. When it gives `null`, `address` is still valid. `null` allocates. |
| `std::mem::release` | `ptr address ->` | Frees the memory of `allocate` or `resize`; `null` is ignored. |
| `std::mem::copy` | `ptr source ptr target uint bytes ->` | Copies bytes between memories that do not overlap. |
| `std::mem::move` | `ptr source ptr target uint bytes ->` | Copies bytes between memories that can overlap. |
| `std::mem::zero` | `ptr target uint bytes ->` | Fills bytes with zeros. |

An arena, a `ptr std::mem::Arena`, hands out its memory one value after the other and frees it all at once: it suits values that live and die together, such as those of one request or one pass.

| Word | Stack | Effect |
| --- | --- | --- |
| `std::mem::arena::create` | `-> ptr std::mem::Arena` | A new arena, on the heap. |
| `std::mem::arena::new[T]` | `ptr std::mem::Arena -> ptr T` | A `T` filled with zeros. |
| `std::mem::arena::array[T]` | `ptr std::mem::Arena uint count -> array T` | `count` elements filled with zeros. |
| `std::mem::arena::allocate` | `ptr std::mem::Arena uint size -> ptr` | `size` bytes, not initialised. |
| `std::mem::arena::clear` | `ptr std::mem::Arena ->` | Frees all of its values, and keeps its first pages for the next ones. |
| `std::mem::arena::release` | `ptr std::mem::Arena ->` | Frees all of its values and the arena. |

A pointer is not checked: using memory after it is freed, or freeing it twice, breaks the heap.

`std/mem` is split in `std/mem/bytes` (`copy`, `move`, `zero`), `std/mem/heap` and `std/mem/arena`.

Without a C library, `std/mem/bytes` also gives the program `memset`, `memcpy`, `memmove` and `memcmp`, which LLVM calls for the loops that it recognises once it optimises.
