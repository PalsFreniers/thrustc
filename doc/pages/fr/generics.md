# Génériques

## Fonctions génériques

```text
fn <nom>[<paramètre>,…] <signature> as <corps> end
```

Une fonction générique prend des paramètres de type entre crochets : `fn max[T]`, `fn swap[A,B]`. Un paramètre peut vouloir des models, `fn max[T is Ordered]` : ses types doivent les satisfaire (voir [Models](models)). Dans sa signature et son corps, un paramètre est un type : il déclare des paramètres et des bindings, et marche avec `sizeof`, `alignof`, les casts `@T` et `@ptr(T)`, les mots `,T` et `.T`, et `istype`. Un paramètre ne peut pas avoir le nom d'un type, d'une fonction ou d'une autre définition, ni d'un mot du langage.

## Instances

`<nom>[<type>,…]` donne les types, dans l'ordre des paramètres : `3 7 max[int]` appelle `max` avec `T` valant `int`, et `addrof max[int]` donne son adresse. Les types sont toujours écrits, ils ne sont pas devinés d'après la pile.

Un type s'écrit comme dans les casts : un nom (un type intégré, une struct, un enum, un `type` ou un `alias`, avec ses espaces de noms : `Box[geo::Point]`), `ptr(T)` pour un pointeur et `array(T)` pour une vue, par exemple `max[ptr(Point)]`. Les autres types composés, comme les types de fonctions, reçoivent un nom avec `alias`.

@example generics

Chaque liste de types compile la fonction une fois, comme une fonction à part nommée avec ses types, par exemple `max[int]`. Deux listes qui désignent les mêmes types la partagent : `max[int]` et `max[int64]` sont la même fonction sur les cibles 64 bits. Les instances sont compilées après le fichier, donc elles voient tous les noms du programme.

## Structs et unions génériques

```text
struct <nom>[<paramètre>,…] <membres> end
union <nom>[<paramètre>,…] <membres> end
```

déclarent une famille de types. `Pair[int,float64]` est un type partout où un type s'écrit : paramètres, bindings, membres, `alloc`, `sizeof`, casts comme `@ptr(Pair[int,int])`, les mots `,Pair[int,int].first` et `.Pair[int,int].first`, et les types d'autres instances, comme `swap[Pair[int,int],int]`. Une struct générique ne s'utilise jamais sans ses types.

@example generic_types

Une instance est créée à sa première utilisation, puisque sa taille sert tout de suite : ses membres voient les noms déclarés avant cette utilisation. Un membre peut être un pointeur vers l'instance elle-même, comme `ptr Node[T]`, mais pas l'instance elle-même, dont la taille serait infinie. Une fonction générique peut prendre et rendre des instances qui utilisent ses paramètres, comme `Pair[A,B]`.

## Paramètres constants

Un paramètre écrit comme un type puis un nom, `[T,uint N]`, est une constante : une instance lui donne une valeur connue à la compilation, comme l'expression d'une `const`, avec des espaces permis entre les crochets : `Stack[int,16]`, `Stack[int, SIZE 2 *]`. Son type est un entier, `bool` ou un enum ([E1009](errors/generics)), et la valeur doit y tenir ([E1010](errors/generics)). L'instance est nommée par la valeur : `Stack[int,8]` et `Stack[int, 4 2 *]` sont donc le même type.

Dans le générique, le paramètre est une constante : il pousse sa valeur, et sert dans les expressions de compilation, les tailles d'`alloc` et les types d'autres instances, `Stack[T, N 2 *]`. Les méthodes d'une struct générique le nomment sans son type : `fn Stack[T,N]:push`.

@example generic_constants

## Paquets de types

```text
fn <nom>[…,T...] … T... <valeurs> … as … end
```

Le dernier paramètre peut être un paquet, `T...` : il prend les types restants, 0 ou plus, comme dans `show[]` et `show[int,str]`, et ne demande aucun model ([E1005](errors/generics)). Un paquet n'est pas un type ([E1011](errors/generics)), il sert de quatre façons :

- `T... values` dans une signature fait un paramètre par type, nommés `values.0`, `values.1`…, et le mot `values` les pousse tous, le dernier en haut : `va_init values end` en fait une `va_list`. Après `->`, `T...` fait un résultat par type.
- `each T v in values go … end` compile son corps une fois par valeur, à partir de la première : `T` est le type de la valeur et `v` la valeur, liée comme par `let`.
- `T...` entre crochets transmet les types : `values show[T...]`, `Tuple[int,T...]`.
- `countof T` est le nombre de types, connu à la compilation : dans le code, `static_assert` et les tailles.

Dans une struct ou une union, `T... items` fait un membre par type, `items.0`, `items.1`…, lus par `pair.items.0` ou `,Tuple[int,str].items.1`. `each` et `countof` ne prennent que les paquets d'un générique ([E1012](errors/generics)).

@example generic_packs

Les opérateurs peuvent aussi être génériques, `operator[T]` : voir les [opérateurs génériques](operators).

## Vérifications

À la déclaration, le compilateur vérifie les paramètres de type et les blocs de la fonction. Le reste est vérifié pour chaque instance, comme si la fonction était écrite avec ses types : `a b >` doit être valide pour les types donnés. Une erreur dans une instance montre d'où vient l'instance, avec une note `instantiated from max[int]`. Une fonction générique jamais utilisée n'est pas vérifiée davantage. `static_assert` avec `istype` peut exiger un type.

Une fonction générique peut utiliser d'autres fonctions génériques, et elle-même avec d'autres types. L'imbrication des instances, de fonctions comme de types, est limitée comme les expansions des macros, par la limite du fichier qui déclare la générique (voir `-E` et `#pragma expansion_limit`).
