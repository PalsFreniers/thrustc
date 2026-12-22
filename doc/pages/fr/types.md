# Types

## Nombres

| Type | Taille |
| --- | --- |
| `int8 int16 int32 int64` | Entiers signés de 8 à 64 bits. |
| `uint8 uint16 uint32 uint64` | Entiers non signés. |
| `int`, `uint` | La taille du mot de la cible. `int` est le même type que `int64` sur les cibles 64 bits et que `int32` sur les cibles 32 bits. |
| `float32`, `float64` | Flottants IEEE. |
| `bool` | `true` ou `false`, stocké dans un octet. |

@example integers

## Conversions

Une valeur se convertit implicitement quand rien ne peut être perdu :

- un entier vers un entier plus large qui contient toutes ses valeurs (`int8` vers `int32`, `uint8` vers `int16`, mais pas `int8` vers `uint32`) ;
- une valeur connue à la compilation (un littéral, une constante, un énumérateur) vers tout type entier où elle tient ;
- `float32` vers `float64`, et un `float64` connu vers `float32` quand il est dans sa plage ;
- `ptr` vers `ptr T` et inversement.

Ces conversions s'appliquent aux opérandes des opérateurs, aux arguments et résultats des fonctions, et à `let` et `peek`. Les branches d'un `if` doivent correspondre exactement.

Toute autre conversion est un cast : `@T` convertit vers `T`, et `@ptr(T)` vers un pointeur sur `T`. Un type composé, comme `ptr ptr int` ou un type de fonction, reçoit un nom avec `alias` pour servir de cible à un cast. Un cast vers un entier plus étroit boucle. Un cast d'un flottant vers un entier sature, et NaN donne 0.

## Flottants

Les opérateurs des flottants sont `+ - * / [+] [-]` et les comparaisons. Un opérateur entre un entier et un flottant convertit l'entier vers le flottant. Il n'y a ni reste, ni opération bit à bit, ni décalage sur les flottants. Les comparaisons suivent IEEE : NaN n'est égal à rien. `[+]` et `[-]` donnent l'opérande qui n'est pas NaN.

@example floats

Le même calcul donne les mêmes bits sur les cinq cibles Linux, sauf pour le signe d'un NaN. Sur `linux-x86`, il faut un processeur avec SSE2, comme un Pentium 4 ou plus récent, et sur `linux-riscv32` un processeur avec les extensions F et D.

Sur les autres cibles, les flottants ont besoin d'une unité de calcul flottant : sans elle, comme sur `elf-riscv32`, les opérateurs des flottants appellent des fonctions comme `__muldf3`, avec lesquelles il faut lier le programme.

## Noms de types

- `alias <type> as <nom>` donne un autre nom au même type. Ils se convertissent librement.
- `type <type> as <nom>` crée un type **distinct** avec la représentation de `<type>`. Seul un cast convertit de l'un à l'autre. Deux valeurs du type se combinent avec les opérateurs de sa source et redonnent le type, les comparaisons donnent un `bool`.
- `model <nom> has … end` liste des méthodes : ses valeurs contiennent une valeur de n'importe quel type qui les a, voir [Models](models).

@example nominal

## Chaînes

`str` est une struct de deux membres, `len` (un `uint`) et `data` (un `ptr uint8`). Un littéral de chaîne est une `str`, une seule valeur sur la pile ; `flatout` donne sa longueur puis son adresse, et `n p @str` en forme une. À la compilation, les chaînes n'ont que `=` et `!=`.

@example strings

## Pointeurs

`ptr` est une adresse d'octets, `ptr T` une adresse de valeurs `T`, voir [Mémoire](memory). Les pointeurs de même type se comparent. `array T` est une vue sur des éléments, voir [Structs, unions et tableaux](aggregates), et `fn … end` un pointeur de fonction, voir [Pointeurs de fonction](function-pointers). `va_list` contient des valeurs de tous types avec leurs types, voir [Fonctions variadiques](variadics).
