# Mémoire et agrégats

Les erreurs de `alloc`, des pointeurs, des structs, des unions et des tableaux, voir [Mémoire](memory) et [Structs, unions et tableaux](aggregates).

## E0501: taille d'alloc invalide

Le nombre d'éléments d'un `alloc` est un entier de compilation d'au moins 1, et `alloc any` prend une taille en octets.

```thrust
alloc int values 0 end
fn main -> int as 0 end
```

Réservez au moins un élément :

```thrust
alloc int values 1 end
fn main -> int as 0 end
```

## E0502: type qui se contient lui-même

Une struct ou une union ne peut pas se contenir elle-même : sa taille serait infinie. Elle peut contenir un pointeur vers elle-même.

```thrust
struct Node int value Node next end
fn main -> int as 0 end
```

Utilisez un pointeur :

```thrust
struct Node int value ptr Node next end
fn main -> int as 0 end
```

## E0503: tableau trop grand

Un membre tableau contient au plus 4096 éléments, et `.*` et `range` empilent au plus 4096 valeurs.

```thrust
struct Big alloc int cells 5000 end end
fn main -> int as 0 end
```

Pointez plutôt vers un `alloc` plus grand :

```thrust
struct Big ptr int cells end
fn main -> int as 0 end
```

## E0504: membre déclaré deux fois

Les membres d'une struct ou d'une union ont chacun leur propre nom.

```thrust
struct Point int x int x end
fn main -> int as 0 end
```

Renommez l'un d'eux :

```thrust
struct Point int x int y end
fn main -> int as 0 end
```

## E0505: struct ou union vide

Une struct ou une union a au moins un membre.

```thrust
struct Empty end
fn main -> int as 0 end
```

Déclarez ses membres :

```thrust
struct Flag bool set end
fn main -> int as 0 end
```

## E0506: membre d'union ambigu

Une union est faite des valeurs de l'un de ses membres, choisi par leurs types exacts. Ici, deux membres de types différents ont les mêmes valeurs sur la pile.

```thrust
struct Pair int a int b end
struct Span int start int stop end
union Shape Pair pair Span span end
fn take Shape s as end
fn main -> int as 1 2 take 0 end
```

Écrivez le membre à travers un pointeur vers lui, puis lisez l'union :

```thrust
struct Pair int a int b end
struct Span int start int stop end
union Shape Pair pair Span span end
alloc Shape shape end
fn take Shape s as end
fn main -> int as 1 2 shape @ptr(Pair) . shape , take 0 end
```

## E0507: valeurs qui ne sont aucun membre de l'union

Les valeurs de la pile doivent avoir les types exacts d'un membre de l'union : aucune conversion n'est faite.

```thrust
union Word uint32 bits float32 real end
fn take Word w as end
fn main -> int as 1 @uint8 take 0 end
```

Empilez les valeurs d'un membre, avec ses types :

```thrust
union Word uint32 bits float32 real end
fn take Word w as end
fn main -> int as 1 @uint32 take 0 end
```

## E0508: membre inconnu

La struct ou l'union n'a pas de membre de ce nom. Le compilateur propose le membre le plus proche.

```thrust
struct Point int x int y end
fn left Point p -> int as p.z end
fn main -> int as 0 end
```

Utilisez l'un de ses membres :

```thrust
struct Point int x int y end
fn left Point p -> int as p.x end
fn main -> int as addrof left _ 0 end
```

## E0509: valeur sans membres

Les membres existent sur les structs et les unions, sur un `ptr` vers l'une d'elles, et sur un `alloc` de l'une d'elles. Les autres valeurs n'en ont pas.

```thrust
alloc int counter end
fn main -> int as counter.value end
```

Lisez la valeur avec `,` :

```thrust
alloc int counter end
fn main -> int as counter , end
```

## E0510: offsetof à travers un pointeur

`offsetof` donne une position à l'intérieur d'une seule struct. Un chemin qui passe par un membre pointeur atteint une autre struct, ailleurs en mémoire.

```thrust
struct Node int value end
struct List ptr Node head end
fn main -> int as offsetof List head.value end
```

Interrogez la struct qui contient le membre :

```thrust
struct Node int value end
struct List ptr Node head end
fn main -> int as offsetof Node value end
```

## E0511: membre de tableau qui n'existe pas

Un tableau n'a que `len`, `data` et ses éléments, `items.2`, dont l'indice s'écrit en chiffres. `len` et `data` sont des valeurs : on ne peut ni les écrire ni prendre leur adresse. Un élément dont l'indice est calculé s'atteint avec `at`.

```thrust
alloc int values 4 end
fn main -> int as values.first end
```

Nommez un élément :

```thrust
alloc int values 4 end
fn main -> int as values.items.0 end
```

## E0512: indice hors limites

L'indice est connu à la compilation et n'est pas un élément du tableau : ils vont de 0 à la longueur moins 1. Dans `range` et `view`, une borne négative compte depuis la fin.

```thrust
alloc int values 4 end
fn main -> int as at values 4 end , end
```

Utilisez un indice du tableau :

```thrust
alloc int values 4 end
fn main -> int as at values 3 end , end
```

## E0513: indice du mauvais type

L'indice de `at` sur un tableau et les bornes de `range` et `view` sont des entiers. Pour un type qui a un `operator at`, les indices sont ceux que prend l'un de ses opérateurs, et un seul : convertissez-les quand plusieurs pourraient les prendre.

```thrust
alloc int values 4 end
fn main -> int as at values true end , end
```

Utilisez un entier :

```thrust
alloc int values 4 end
fn main -> int as at values 0 end , end
```

## E0514: plage invalide

`range` et `view` prennent `[ début : fin ]`, et `range` aussi `[ début : fin : pas ]`. Chaque partie peut être omise, pas le `:`, et le pas n'est pas 0.

```thrust
alloc int values 4 end
fn main -> int as values.range [ 1 ] end
```

Écrivez le `:` :

```thrust
alloc int values 4 end
fn main -> int as values.range [ 1 : 2 ] end
```

## E0515: tableau de longueur inconnue

`.*` et `range` empilent une valeur par élément : le compilateur doit donc connaître la longueur, celle d'un `alloc` ou d'un membre tableau. La longueur d'un paramètre `array T` n'est connue qu'à l'exécution.

```thrust
fn first array int values -> int as values.range [ 0 : 1 ] end
fn main -> int as 0 end
```

Utilisez `at` ou `view`, qui marchent sur tout tableau :

```thrust
fn first array int values -> int as at values 0 end , end
fn main -> int as addrof first _ 0 end
```

## E0516: pointeur attendu

`,` et `.` demandent un `ptr T`, et `,8` à `.64` un pointeur quelconque. Les membres, `,T` et `.T`, `at` et `view` demandent aussi une adresse ou un tableau.

```thrust
fn main -> int as 5 , end
```

Utilisez l'adresse de la mémoire à lire :

```thrust
alloc int counter end
fn main -> int as counter , end
```

## E0517: valeur qui ne peut pas être stockée

`.` écrit les valeurs sous l'adresse dans le type vers lequel pointe le pointeur, avec les conversions d'un argument. La note montre où la valeur est stockée.

```thrust
alloc int counter end
fn main -> int as true counter . 0 end
```

Stockez une valeur du type de la mémoire :

```thrust
alloc int counter end
fn main -> int as 5 counter . 0 end
```

## W0501: indice hors limites sans vérification

Avec `--unsafe-arrays`, un indice hors limites connu à la compilation n'est qu'un warning, et le programme lit ou écrit hors du tableau.

```thrust
// thrust --unsafe-arrays
alloc int values 4 end
fn main -> int as at values 4 end , end
```

Utilisez un indice du tableau :

```thrust
// thrust --unsafe-arrays
alloc int values 4 end
fn main -> int as at values 3 end , end
```
