# set

`addin "std/set"` donne `std::set::Set[T]`, des éléments d'un type `T` présents une seule fois, sur le tas ou dans une arène. Ses méthodes le prennent par pointeur, `addrof s :insert`. Ses éléments sont comme les clés d'une [map](library/map) : les mêmes types, le même ordre, et une copie des octets d'un `str`.

@example sets

| Mot | Pile | Effet |
| --- | --- | --- |
| `set::new[T]` | `-> Set[T]` | Un ensemble vide sur le tas ; il prend de la mémoire en grandissant. |
| `set::new_in[T]` | `ptr mem::Arena pool -> Set[T]` | Un ensemble vide dans une arène : sa mémoire part avec l'arène. |
| `:insert` | `T value ptr Set[T] -> bool` | Ajoute `value`, à la fin : `true` quand il n'était pas là. |
| `:remove` | `T value ptr Set[T] -> bool` | Retire `value` : `true` quand il était là. Le dernier élément prend sa place. |
| `:contains` | `T value ptr Set[T] -> bool` | Si `value` est là. |
| `:len` | `ptr Set[T] -> uint` | Le nombre d'éléments. |
| `:view` | `ptr Set[T] -> array T` | Les éléments dans leur ordre, valable jusqu'à ce que l'ensemble change. |
| `:clear` | `ptr Set[T]` | Vide l'ensemble et garde sa mémoire. |
| `:free` | `ptr Set[T]` | Rend sa mémoire du tas, et le vide ; la mémoire d'une arène part avec l'arène. |

## Deux ensembles

Ces mots changent l'ensemble en haut de la pile et ne font que lire l'autre : `addrof b addrof a :union` ajoute les éléments de `b` à `a`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `:union` | `ptr Set[T] other ptr Set[T]` | Ajoute les éléments de `other`. |
| `:intersect` | `ptr Set[T] other ptr Set[T]` | Ne garde que les éléments qui sont aussi dans `other`. |
| `:difference` | `ptr Set[T] other ptr Set[T]` | Retire les éléments qui sont dans `other`. |
| `:is_subset` | `ptr Set[T] other ptr Set[T] -> bool` | Si tous les éléments sont dans `other` ; les deux ensembles restent tels quels. |
