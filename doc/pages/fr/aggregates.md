# Structs, unions et tableaux

## Structs

```text
struct <nom> <type> <membre> … end
```

Une struct regroupe des valeurs. Sur la pile, c'est une seule valeur : `dup`, `<>` et `_` agissent sur la struct entière. Les membres sont alignés et la taille comprend le remplissage final. `#pragma pack` avant la struct retire le remplissage, et `#pragma pack N` limite l'alignement à `N`.

@example structs

Une struct se forme à partir des valeurs de ses membres, dans leur ordre, par un cast : `3 4 @Vec`. `let`, `peek`, `ret` et le `end` d'une fonction la forment d'eux-mêmes, d'après le type qu'ils attendent. Partout ailleurs, comme pour les arguments d'une fonction, le cast s'écrit. `flatout` est l'inverse : il remplace une struct par ses membres, le dernier au sommet.

Les deux descendent d'un seul niveau : un membre qui est une struct est une valeur, donc une `Line` de deux points s'écrit `1 2 @Point 3 4 @Point @Line`. Les éléments d'un membre tableau sont donnés et empilés un par un.

@example flatout

`sizeof`, `alignof` et `offsetof <struct> <membre>` donnent la disposition. Une struct peut contenir un pointeur sur elle-même, mais pas elle-même.

## Tableaux

Un membre tableau se déclare avec `alloc` dans une struct ou une union, avec au plus 4096 éléments :

```text
struct Grid alloc int cells 4 end int tag end
```

Les tableaux s'utilisent par des **vues** : `array T` est une longueur (`len`, un `uint`) et l'adresse des éléments (`data`, un `ptr T`). Une vue est une seule valeur, comme une struct : `flatout` donne sa longueur puis son adresse, et `n p @array(int)` en forme une. Un `alloc` de plusieurs éléments et un membre tableau empilent une vue.

| Mot | Effet |
| --- | --- |
| `at <tableau> <indice> end` | Empile un `ptr T` vers l'élément. |
| `a.len`, `a.data` | La longueur et l'adresse. |
| `a.items.2` | L'élément 2, l'indice écrit en chiffres. |
| `a.*` | Empile tous les éléments, le dernier au sommet. |
| `a.range [ début : fin : pas ]` | Empile certains éléments, comme les slices de Python. |
| `a.view [ début : fin ]` | Empile une vue sur une partie du tableau. |

Dans `range` et `view`, une borne peut être omise et une borne négative compte depuis la fin. `range` prend des valeurs connues à la compilation et demande un tableau dont la longueur est connue (un `alloc` ou un membre tableau), parce que le nombre de valeurs qu'il empile doit être connu. `view` prend des valeurs calculées à l'exécution, marche sur n'importe quelle vue et n'a pas de pas.

`a.items.2` est un raccourci de `at a 2 end ,`, sur un `alloc`, une vue et un membre tableau : `s.cells.items.2`, `p.cells.items.2` à travers un pointeur, `,Grid.cells.items.2`, et `.Grid.cells.items.2` pour l'écrire. Il continue dans les membres de l'élément, `s.corners.items.1.x`, et `addrof a.items.2` donne son adresse. Un membre tableau a aussi `len` et `data` : `s.cells.len` est sa longueur, connue à la compilation.

Un programme donne `at` à ses propres types avec [`operator at`](operators).

@example arrays

`at`, `items` et `view` vérifient leurs bornes. Quand les valeurs sont connues à la compilation, un indice hors du tableau est une erreur de compilation. Sinon le programme s'arrête à l'exécution : sous Linux il écrit `<fichier>:<ligne>:<colonne>: index 7 out of the bounds of 4 elements`, ou `range 1..6` pour `view`, sur la sortie d'erreur après les fonctions de `#pragma atexit`, et sort avec le code 101 ; sans système, il s'arrête sur une instruction invalide. `--unsafe-arrays` retire les vérifications à l'exécution, et les erreurs de compilation deviennent des avertissements. Déplacer un pointeur `data` avec `+` n'est jamais vérifié.

@example bounds_error

## Unions

```text
union <nom> <type> <membre> … end
```

Tous les membres d'une union partagent les mêmes octets, et sa taille est celle de son plus grand membre. Sur la pile, une union est une seule valeur. Elle est formée à partir de la valeur d'un de ses membres, avec son type exact, ou des éléments d'un membre tableau, partout où une union est attendue : arguments, résultats, `let`, `peek` et `.`. Quand plusieurs membres correspondent, celui qui a le plus de valeurs est choisi, et une égalité entre des types différents est une erreur. `u.membre` lit les octets de l'union comme ce membre.

@example unions

@example union_error
