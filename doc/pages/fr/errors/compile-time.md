# Compilation

Les erreurs des expressions évaluées pendant la compilation : constantes, `static_assert`, `istype` et `offset`, voir [Compilation](compile-time).

## E0801: expression de compilation sans valeur unique

Une expression de compilation, comme la valeur d'un `const`, laisse exactement une valeur sur sa pile à son `end`.

```thrust
const PAIR 1 2 end
fn main -> int as 0 end
```

Combinez les valeurs en une seule :

```thrust
const SUM 1 2 + end
fn main -> int as 0 end
```

## E0802: mot indisponible à la compilation

Une expression de compilation utilise des littéraux, des constantes, des énumérateurs, les mots de pile, les opérateurs, les casts, `sizeof`, `alignof`, `offsetof`, `istype`, `offset` et `reset`. Les fonctions, la mémoire et les autres intrinsèques n'existent qu'à l'exécution du programme.

```thrust
fn answer -> int as 42 end
const ANSWER answer end
fn main -> int as 0 end
```

Écrivez la valeur avec ce qu'une expression de compilation accepte :

```thrust
const ANSWER 42 end
fn main -> int as 0 end
```

## E0803: pas d'offset invalide

`offset` empile la position courante, puis l'avance du pas situé en dessous : un `int` connu. `reset` l'empile et la remet à 0.

```thrust
const FIRST true offset end
fn main -> int as 0 end
```

Donnez un pas entier :

```thrust
const FIRST 8 offset end
fn main -> int as 0 end
```

## E0804: assertion qui n'est pas un bool

La condition de `static_assert` est un `bool` connu à la compilation.

```thrust
static_assert "not empty" 4 end
fn main -> int as 0 end
```

Comparez la valeur :

```thrust
static_assert "not empty" 4 0 > end
fn main -> int as 0 end
```

## E0805: assertion échouée

La condition de `static_assert` est `false` : la compilation s'arrête avec son message.

```thrust
const LIMIT 10 end
static_assert "LIMIT is at most 8" LIMIT 8 <= end
fn main -> int as 0 end
```

Modifiez le code pour que la condition soit vraie :

```thrust
const LIMIT 8 end
static_assert "LIMIT is at most 8" LIMIT 8 <= end
fn main -> int as 0 end
```

## E0806: offset dans une assertion différée

Une assertion qui demande le type d'un binding `any` est vérifiée quand la fonction est compilée, après les autres expressions de compilation. `offset` et `reset` ne donneraient alors plus les mêmes valeurs.

```thrust
fn main -> int as
  1 let any v in static_assert "int" 8 offset _ istype v int end end
  0
end
```

Gardez `offset` et `reset` hors de cette assertion :

```thrust
fn main -> int as
  1 let any v in static_assert "int" istype v int end end
  0
end
```

## E0807: nom sans type

`istype` interroge le type d'une constante, d'un `alloc`, d'un paramètre ou d'un binding. Les intrinsèques, les fonctions et les macros n'ont pas de type.

```thrust
static_assert "int" istype dup int end
fn main -> int as 0 end
```

Interrogez un nom qui a un type :

```thrust
const LIMIT 10 end
static_assert "int" istype LIMIT int end
fn main -> int as 0 end
```

## E0808: type connu seulement plus tard

Le type d'un binding `any` est connu quand la fonction est compilée. Seuls `static_assert` et le code de la fonction peuvent le demander, pas les autres expressions de compilation comme la taille d'un `alloc`.

```thrust
fn main -> int as
  1 let any v in alloc int buffer istype v int @int 1 + end end
  0
end
```

Demandez-le dans le code, avec une branche :

```thrust
fn main -> int as
  1 let any v in if istype v int go alloc int buffer 2 end end end
  0
end
```

## E0809: division par zéro

Le diviseur de `/` ou de `%` vaut 0 dans une expression de compilation.

```thrust
const PARTS 0 end
const SIZE 64 PARTS / end
fn main -> int as 0 end
```

Utilisez un diviseur qui n'est pas 0 :

```thrust
const PARTS 4 end
const SIZE 64 PARTS / end
fn main -> int as 0 end
```

## E0810: assert sans bool

Le bloc d'un `assert` laisse un `bool` au-dessus des valeurs dont il part, la condition du test. Il laisse un autre type, plusieurs valeurs ou aucune, ou prend des valeurs en dessous.

```thrust
// thrust --tests
test "sum" assert "1 plus 2" 1 2 + end end
```

Comparez la valeur pour obtenir un `bool` :

```thrust
// thrust --tests
test "sum" assert "1 plus 2 is 3" 1 2 + 3 = end end
```

## W0801: noms différents d'un même type

`istype` compare les types eux-mêmes : un `alias` est un autre nom du même type, donc `istype` donne `true` pour les deux noms. Utilisez `type` pour créer un type distinct.

```thrust
alias int as Count
const N 3 end
static_assert "count" istype N Count end
fn main -> int as 0 end
```

Interrogez le type lui-même, ou faites de `Count` un type distinct avec `type` :

```thrust
alias int as Count
const N 3 end
static_assert "count" istype N int end
fn main -> int as 0 end
```
