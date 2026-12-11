# mem

`addin "std/mem"` donne la mémoire dynamique, sous Linux : la mémoire vient de pages que le programme demande au système. Chaque allocation est alignée sur 16 octets, et donne `null` (ou une vue vide) quand le système refuse de la mémoire. Avec [`defer`](control-flow), la mémoire est libérée là où elle est prise :

@example dynamic_memory

Le tas garde les valeurs libérées une à une. Un bloc libéré fusionne avec les blocs libres qui l'entourent, et un bloc de plus de 256 Kio a ses propres pages, rendues au système quand il est libéré.

| Mot | Pile | Effet |
| --- | --- | --- |
| `std::mem::new[T]` | `-> ptr T` | Un `T` rempli de zéros. |
| `std::mem::array[T]` | `uint count -> array T` | `count` éléments remplis de zéros. |
| `std::mem::free[T]` | `ptr T ->` | Libère une valeur de `new`. |
| `std::mem::free_array[T]` | `array T ->` | Libère les éléments de `array`. |
| `std::mem::allocate` | `uint size -> ptr` | `size` octets, non initialisés. |
| `std::mem::resize` | `ptr address uint size -> ptr` | La mémoire de `address` avec `size` octets, déplacée quand elle grandit, ses octets gardés. Quand il donne `null`, `address` reste valide. `null` alloue. |
| `std::mem::release` | `ptr address ->` | Libère la mémoire de `allocate` ou `resize` ; `null` est ignoré. |
| `std::mem::copy` | `ptr source ptr target uint bytes ->` | Copie des octets entre deux mémoires qui ne se chevauchent pas. |
| `std::mem::move` | `ptr source ptr target uint bytes ->` | Copie des octets entre deux mémoires qui peuvent se chevaucher. |
| `std::mem::zero` | `ptr target uint bytes ->` | Remplit des octets de zéros. |

Une arène, un `ptr std::mem::Arena`, distribue sa mémoire une valeur après l'autre et la libère d'un coup : elle convient aux valeurs qui vivent et meurent ensemble, comme celles d'une requête ou d'une passe.

| Mot | Pile | Effet |
| --- | --- | --- |
| `std::mem::arena::create` | `-> ptr std::mem::Arena` | Une nouvelle arène, sur le tas. |
| `std::mem::arena::new[T]` | `ptr std::mem::Arena -> ptr T` | Un `T` rempli de zéros. |
| `std::mem::arena::array[T]` | `ptr std::mem::Arena uint count -> array T` | `count` éléments remplis de zéros. |
| `std::mem::arena::allocate` | `ptr std::mem::Arena uint size -> ptr` | `size` octets, non initialisés. |
| `std::mem::arena::clear` | `ptr std::mem::Arena ->` | Libère toutes ses valeurs, et garde ses premières pages pour les suivantes. |
| `std::mem::arena::release` | `ptr std::mem::Arena ->` | Libère toutes ses valeurs et l'arène. |

Un pointeur n'est pas vérifié : utiliser une mémoire après l'avoir libérée, ou la libérer deux fois, casse le tas.

`std/mem` se découpe en `std/mem/bytes` (`copy`, `move`, `zero`), `std/mem/heap` et `std/mem/arena`.

Sans bibliothèque C, `std/mem/bytes` donne aussi au programme `memset`, `memcpy`, `memmove` et `memcmp`, que LLVM appelle pour les boucles qu'il reconnaît quand il optimise.
