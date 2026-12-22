# map

`addin "std/map"` donne `std::map::Map[K,V]`, des valeurs d'un type `V` trouvées par leurs clés d'un type `K`, sur le tas ou dans une arène. Ses méthodes la prennent par pointeur, `addrof m :get`, et elle garde ses clés dans l'ordre où elles sont arrivées.

@example word_count

| Mot | Pile | Effet |
| --- | --- | --- |
| `map::new[K,V]` | `-> Map[K,V]` | Une map vide sur le tas ; elle prend de la mémoire en grandissant. |
| `map::new_in[K,V]` | `ptr mem::Arena pool -> Map[K,V]` | Une map vide dans une arène : sa mémoire part avec l'arène. |
| `:insert` | `K key V value ptr Map[K,V] -> Option[V]` | Donne à `key` la valeur `value`, et rend la valeur qu'elle avait, `none` pour une nouvelle clé. |
| `:get` | `K key ptr Map[K,V] -> Option[V]` | La valeur de `key`. |
| `:get_ptr` | `K key ptr Map[K,V] -> Option[ptr V]` | L'adresse de la valeur de `key`, pour la changer sur place. |
| `at m key end` | `-> ptr V` | L'adresse de la valeur de `key`, pour la lire avec `,` ou l'écrire avec `.` ; une clé absente arrête le programme avec `std::map::Map at: the key is not in the map` et le code 101. `m` est une `Map[K,V]` ou un `ptr Map[K,V]`. |
| `:remove` | `K key ptr Map[K,V] -> Option[V]` | Retire `key` et donne sa valeur. |
| `:contains` | `K key ptr Map[K,V] -> bool` | Si `key` est là. |
| `:len` | `ptr Map[K,V] -> uint` | Le nombre de clés. |
| `:keys` | `ptr Map[K,V] -> array K` | Les clés, dans leur ordre. |
| `:values` | `ptr Map[K,V] -> array V` | Les valeurs, dans l'ordre des clés. |
| `:clear` | `ptr Map[K,V]` | Vide la map et garde sa mémoire. |
| `:free` | `ptr Map[K,V]` | Rend sa mémoire du tas, et la vide ; la mémoire d'une arène part avec l'arène. Ce que pointent les valeurs n'est pas libéré. |

Une nouvelle clé va à la fin, et une nouvelle valeur pour une clé la laisse à sa place. `:remove` met la dernière clé à la place de celle retirée : l'ordre change alors. Les adresses et les vues sont valables jusqu'à ce que la map change. Toutes les opérations sur une clé prennent le même temps en moyenne, quelle que soit la taille de la map.

Une mémoire que le système refuse arrête le programme avec `std::map: the system refused memory`. Rien n'empêche une copie d'une map d'utiliser sa mémoire après un `:free` : une map s'utilise par un seul binding.

## Clés

Une clé est un entier, un `bool`, un `str`, ou tout type qui a une méthode `:hash` et un opérateur `=`, voir [hash](library/hash) :

@example map_keys

Les octets d'une clé `str` sont copiés dans la mémoire de la map : la chaîne peut donc changer ou disparaître ensuite. Une valeur `str` n'est pas copiée : ses octets doivent vivre aussi longtemps que la map s'en sert.
