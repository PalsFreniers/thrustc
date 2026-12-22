# list

`addin "std/list"` donne `std::list::List[T]`, des éléments d'un type `T` les uns après les autres qui grandissent à mesure qu'on les ajoute, sur le tas ou dans une arène. Ses méthodes la prennent par pointeur, `addrof l :push`.

@example lists

## Créer et libérer

| Mot | Pile | Effet |
| --- | --- | --- |
| `list::new[T]` | `-> List[T]` | Une liste vide sur le tas ; elle prend de la mémoire en grandissant. |
| `list::new_in[T]` | `ptr mem::Arena pool -> List[T]` | Une liste vide dans une arène : sa mémoire part avec l'arène. |
| `:free` | `ptr List[T]` | Rend sa mémoire du tas, et la vide ; la mémoire d'une arène part avec l'arène. Ce que pointent les éléments n'est pas libéré. |

Une `List[T]` a les champs `data`, `len`, `capacity` et `pool`, comme une `str::String`. La capacité double quand elle est trop petite, 4 éléments au moins. Une mémoire que le système refuse arrête le programme avec `std::list::List: the system refused memory`. Rien n'empêche une copie d'une liste d'utiliser sa mémoire après un `:free` : une liste s'utilise par un seul binding.

## Éléments

| Mot | Pile | Effet |
| --- | --- | --- |
| `:len` | `ptr List[T] -> uint` | Le nombre d'éléments. |
| `:view` | `ptr List[T] -> array T` | Les éléments en vue, valable jusqu'à ce que la liste grandisse ou soit libérée. |
| `:get` | `uint i ptr List[T] -> T` | L'élément `i`. |
| `:try_get` | `uint i ptr List[T] -> Option[T]` | L'élément `i`, `none` hors de la liste. |
| `at l i end` | `-> ptr T` | L'adresse de l'élément `i`, pour le lire avec `,` ou l'écrire avec `.`, valable jusqu'à ce que la liste grandisse ou soit libérée. `l` est une `List[T]` ou un `ptr List[T]`. |
| `:set` | `T value uint i ptr List[T]` | Remplace l'élément `i`. |
| `:push` | `T value ptr List[T]` | Ajoute `value` à la fin. |
| `:pop` | `ptr List[T] -> Option[T]` | Retire le dernier élément et le donne, `none` quand la liste est vide. |
| `:insert` | `uint i T value ptr List[T]` | Met `value` en `i`, avant les éléments qui y sont ; `i` peut valoir la longueur. |
| `:remove` | `uint i ptr List[T] -> T` | Retire l'élément `i` et le donne. |
| `:remove_range` | `uint first uint last ptr List[T]` | Retire les éléments de `first` à `last`, `last` exclu. |
| `:extend` | `array T values ptr List[T]` | Ajoute les éléments de `values` à la fin. |
| `:clear` | `ptr List[T]` | Vide la liste et garde sa mémoire. |
| `:reserve` | `uint extra ptr List[T]` | De la place pour `extra` éléments de plus. |
| `:truncate` | `uint size ptr List[T]` | Garde les `size` premiers éléments ; un `size` plus long ne change rien. |
| `:swap` | `uint i uint j ptr List[T]` | Échange les éléments `i` et `j`. |
| `:reverse` | `ptr List[T]` | Les éléments dans l'autre ordre. |

Un indice hors de la liste arrête le programme avec le nom de la méthode, ou `std::list::List at`, comme `std::list::List:get: the index is out of the list`, et le code 101 ; `:try_get` et `:pop` donnent `none` à la place.

## Chercher et trier

| Mot | Pile | Effet |
| --- | --- | --- |
| `:find` | `T value ptr List[T] -> Option[ptr T]` | Le premier élément égal à `value`, pour le lire ou le changer. |
| `:contains` | `T value ptr List[T] -> bool` | Si un élément est égal à `value`. |
| `:sort_by` | `fn T T -> bool end before ptr List[T]` | Trie la liste avec `before`, vrai quand son premier élément vient avant le second. |

`:find` et `:contains` comparent avec `=` : sur un type qui ne compare pas, comme un struct, elles sont une erreur là où elles sont utilisées. Le tri est stable, les éléments égaux gardent leur ordre : il fusionne des suites, dans une mémoire du tas de la taille de la liste, rendue à la fin.
