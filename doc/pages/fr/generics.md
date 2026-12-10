# Génériques

## Fonctions génériques

```text
fn <nom>[<paramètre>,…] <signature> as <corps> end
```

Une fonction générique prend des paramètres de type entre crochets, écrits sans espace : `fn max[T]`, `fn swap[A,B]`. Dans sa signature et son corps, un paramètre est un type : il déclare des paramètres et des bindings, et marche avec `sizeof`, `alignof`, les casts `@T` et `@ptr(T)`, les mots `,T` et `.T`, et `istype`. Un paramètre ne peut pas avoir le nom d'un type, d'une fonction ou d'une autre définition, ni d'un mot du langage.

## Instances

`<nom>[<type>,…]` donne les types, dans l'ordre des paramètres : `3 7 max[int]` appelle `max` avec `T` valant `int`, et `addrof max[int]` donne son adresse. Les types sont toujours écrits, ils ne sont pas devinés d'après la pile.

Un type s'écrit comme dans les casts : un nom (un type intégré, une struct, un enum, un `type` ou un `alias`), `ptr(T)` pour un pointeur et `array(T)` pour une vue, par exemple `max[ptr(Point)]`. Les autres types composés, comme les types de fonctions, reçoivent un nom avec `alias`.

@example generics

Chaque liste de types compile la fonction une fois, comme une fonction à part nommée avec ses types, par exemple `max[int]`. Deux listes qui désignent les mêmes types la partagent : `max[int]` et `max[int64]` sont la même fonction sur les cibles 64 bits. Les instances sont compilées après le fichier, donc elles voient tous les noms du programme.

## Vérifications

À la déclaration, le compilateur vérifie les paramètres de type et les blocs de la fonction. Le reste est vérifié pour chaque instance, comme si la fonction était écrite avec ses types : `a b >` doit être valide pour les types donnés. Une erreur dans une instance montre d'où vient l'instance, avec une note `instantiated from max[int]`. Une fonction générique jamais utilisée n'est pas vérifiée davantage. `static_assert` avec `istype` peut exiger un type.

Une fonction générique peut utiliser d'autres fonctions génériques, et elle-même avec d'autres types. L'imbrication des instances est limitée comme les expansions des macros, par la limite du fichier qui déclare la fonction (voir `-E` et `#pragma expansion_limit`).
