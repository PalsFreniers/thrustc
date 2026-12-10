# Standard library

The standard library comes with the compiler, in `lib`: `addin "mem"` finds it without `-I`, see [Command line](cli). Its names are in namespaces, such as `mem::new[Point]`.

## mem

`addin "mem"` gives dynamic memory, on Linux: the memory comes from pages that the program asks the system for. Every allocation is aligned on 16 bytes, and gives `null` (or an empty view) when the system refuses memory. Paired with [`defer`](control-flow), the memory is freed where it is taken:

@example dynamic_memory

The heap holds the values that are freed one by one. A freed block merges with the free blocks around it, and a block larger than 256 KiB has pages of its own, given back to the system when it is freed.

| Word | Stack | Effect |
| --- | --- | --- |
| `mem::new[T]` | `-> ptr T` | A `T` filled with zeros. |
| `mem::array[T]` | `uint count -> array T` | `count` elements filled with zeros. |
| `mem::free[T]` | `ptr T ->` | Frees a value of `new`. |
| `mem::free_array[T]` | `array T ->` | Frees the elements of `array`. |
| `mem::allocate` | `uint size -> ptr` | `size` bytes, not initialised. |
| `mem::resize` | `ptr address uint size -> ptr` | The memory of `address` with `size` bytes, moved when it grows, its bytes kept. When it gives `null`, `address` is still valid. `null` allocates. |
| `mem::release` | `ptr address ->` | Frees the memory of `allocate` or `resize`; `null` is ignored. |
| `mem::copy` | `ptr source ptr target uint bytes ->` | Copies bytes between memories that do not overlap. |
| `mem::zero` | `ptr target uint bytes ->` | Fills bytes with zeros. |

An arena, a `ptr mem::Arena`, hands out its memory one value after the other and frees it all at once: it suits values that live and die together, such as those of one request or one pass.

| Word | Stack | Effect |
| --- | --- | --- |
| `mem::arena::create` | `-> ptr mem::Arena` | A new arena, on the heap. |
| `mem::arena::new[T]` | `ptr mem::Arena -> ptr T` | A `T` filled with zeros. |
| `mem::arena::array[T]` | `ptr mem::Arena uint count -> array T` | `count` elements filled with zeros. |
| `mem::arena::allocate` | `ptr mem::Arena uint size -> ptr` | `size` bytes, not initialised. |
| `mem::arena::clear` | `ptr mem::Arena ->` | Frees all of its values, and keeps its first pages for the next ones. |
| `mem::arena::release` | `ptr mem::Arena ->` | Frees all of its values and the arena. |

A pointer is not checked: using memory after it is freed, or freeing it twice, breaks the heap.

See [Option and Result](options) for `addin "option"`.
