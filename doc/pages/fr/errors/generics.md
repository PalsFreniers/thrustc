# Génériques

Les erreurs des fonctions, structs et unions génériques : leurs paramètres de type, et les types donnés à leurs instances, voir [Génériques](generics).

## E1001: générique sans ses types

Une fonction, une struct ou une union générique s'utilise par une instance, avec ses types entre crochets : `max[int]`, `Pair[int,int]`. Les types ne sont jamais devinés d'après la pile.

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max end
```

Donnez les types :

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

## E1002: mauvais nombre de types

Une instance donne un type pour chaque paramètre de type de la fonction, dans l'ordre.

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int,int] end
```

Donnez autant de types qu'il y a de paramètres :

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

## E1003: types donnés à un nom qui n'est pas générique

Seule une fonction, une struct ou une union générique prend des types entre crochets.

```thrust
fn double int n -> int as n 2 * end
fn main -> int as 3 double[int] end
```

Retirez les types, ou rendez la fonction générique :

```thrust
fn double int n -> int as n 2 * end
fn main -> int as 3 double end
```

## E1004: liste de types mal formée

Les types sont entre `[` et `]`, séparés par des virgules, sans espace puisque la liste fait partie du mot. Un pointeur s'écrit `ptr(T)` et une vue `array(T)`.

```thrust
fn first[T] ptr T place -> T as place ,T end
alloc int value end
fn main -> int as value first[ptr int] end
```

Écrivez le pointeur comme dans les casts :

```thrust
fn first[T] ptr T place -> T as place ,T end
alloc int value end
fn main -> int as value first[int] end
```

## E1005: paramètres de type mal formés

Les paramètres de type d'une fonction générique sont des noms, séparés par des virgules entre `[` et `]`, sans espace. Un nom est fait de lettres, de chiffres et de `_`, et ne commence pas par un chiffre.

```thrust
fn max[T,] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

Retirez le paramètre vide :

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

## E1006: paramètre de type en double

Chaque paramètre de type d'une fonction a son propre nom.

```thrust
fn pair[T,T] T a T b -> T T as a b end
fn main -> int as 1 2 pair[int,int] _ end
```

Renommez l'un des deux :

```thrust
fn pair[A,B] A a B b -> A B as a b end
fn main -> int as 1 2 pair[int,int] _ end
```

## E1007: paramètre de type qui cache un nom

Un paramètre de type ne peut pas avoir le nom d'un type, d'une fonction ou d'une autre définition, ni d'un mot du langage : dans la fonction, le nom ne voudrait plus dire la même chose.

```thrust
fn max[int] int a int b -> int as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

Choisissez un autre nom :

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

## E1008: limite d'instanciation dépassée

Une fonction générique qui s'utilise elle-même avec de nouveaux types, comme `ptr(T)` à partir de `T`, crée une nouvelle instance à chaque niveau et ne finit jamais ; de même pour une struct générique dont un membre pointe vers une telle instance. La profondeur est limitée comme les expansions des macros, par la limite du fichier qui déclare la générique.

```thrust
fn deep[T] T a -> T as 0 @ptr(T) deep[ptr(T)] _ a end
fn main -> int as 1 deep[int] end
```

Utilisez les mêmes types, ou arrêtez la récursion avec une fonction qui n'est pas générique :

```thrust
fn deep[T] T a -> T as a end
fn main -> int as 1 deep[int] end
```
