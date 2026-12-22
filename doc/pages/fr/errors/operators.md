# Opérateurs et pointeurs de fonction

Les erreurs des opérateurs qu'un programme définit et des pointeurs de fonction, voir [Opérateurs](operators) et [Pointeurs de fonction](function-pointers).

## E0701: opérateur qui ne peut pas être défini

`operator` est suivi de l'un des opérateurs qu'un programme peut définir : `+ - * / % << >> & | ^ = != < > <= >= [+] [-]`, les unaires `~` et `!`, `,` et `.` pour les pointeurs, et `at`. Les autres intrinsèques, comme `dup`, gardent leur sens.

```thrust
struct Vec int x int y end
operator dup Vec v -> Vec Vec as v v end
fn main -> int as 0 end
```

Écrivez plutôt une fonction :

```thrust
struct Vec int x int y end
fn twice Vec v -> Vec Vec as v v end
fn main -> int as addrof twice _ 0 end
```

## E0702: opérateur unaire strict

`strict` fixe l'ordre des deux opérandes d'un opérateur binaire. Un opérateur unaire n'en a qu'un.

```thrust
struct Vec int x int y end
operator strict ~ Vec v -> Vec as v.y v.x end
fn main -> int as 0 end
```

Retirez `strict` :

```thrust
struct Vec int x int y end
operator ~ Vec v -> Vec as v.y v.x end
fn main -> int as 0 end
```

## E0703: mauvais nombre d'opérandes

Un opérateur a un paramètre par opérande : deux pour un opérateur binaire, un pour `~` et `!`. `operator at` prend un conteneur et au moins un indice.

```thrust
struct Vec int x int y end
operator + Vec a -> Vec as a end
fn main -> int as 0 end
```

Déclarez chaque opérande :

```thrust
struct Vec int x int y end
operator + Vec a Vec b -> Vec as a.x b.x + a.y b.y + end
fn main -> int as 0 end
```

## E0704: opérateur de lecture ou d'écriture invalide

`,` et `.` ont des formes fixes : `operator , ptr T nom -> T as ... end` lit un `T`, et `operator strict . T valeur ptr T cible as ... end` en écrit un.

```thrust
struct Vec int x int y end
operator . Vec v ptr Vec target as end
fn main -> int as 0 end
```

Écrivez `.` avec `strict` :

```thrust
struct Vec int x int y end
operator strict . Vec v ptr Vec target as end
fn main -> int as 0 end
```

## E0705: résultat d'opérateur invalide

Une comparaison renvoie un `bool`, et les autres opérateurs renvoient une valeur.

```thrust
struct Vec int x int y end
operator = Vec a Vec b -> int as 0 end
fn main -> int as 0 end
```

Renvoyez un `bool` :

```thrust
struct Vec int x int y end
operator = Vec a Vec b -> bool as a.x b.x = end
fn main -> int as 0 end
```

## E0706: opérateur défini deux fois

Un opérateur a une seule définition pour des types donnés. Sans `strict`, il prend aussi ses opérandes dans l'autre ordre. Le compilateur définit déjà les opérateurs des types de base, et des types faits à partir d'eux avec `type`.

```thrust
struct Vec int x int y end
operator + Vec a Vec b -> Vec as a end
operator + Vec a Vec b -> Vec as b end
fn main -> int as 0 end
```

Gardez une seule définition :

```thrust
struct Vec int x int y end
operator + Vec a Vec b -> Vec as a end
fn main -> int as 0 end
```

## E0707: opérateur du programme dans une expression de compilation

Un opérateur du programme est une fonction, et les fonctions ne s'exécutent qu'avec le programme. Une expression de compilation, comme un `const`, ne peut pas l'utiliser.

```thrust
type int as Cents
operator strict * Cents price int count -> Cents as price @int count * @Cents end
const TOTAL 250 @Cents 3 * end
fn main -> int as 0 end
```

Calculez la valeur avec les types de base :

```thrust
type int as Cents
operator strict * Cents price int count -> Cents as price @int count * @Cents end
const TOTAL 250 3 * end
fn main -> int as 0 end
```

## E0708: type de fonction invalide

Un type de fonction liste les types des paramètres, puis `->` et les types des résultats, puis `end`.

```thrust
alias fn int -> int -> int end as Pair
fn main -> int as 0 end
```

Listez tous les résultats après un seul `->` :

```thrust
alias fn int -> int int end as Pair
fn main -> int as 0 end
```

## E0709: funcall sans pointeur de fonction

`funcall` appelle la fonction dont l'adresse est au sommet de la pile, avec les arguments en dessous.

```thrust
fn double int n -> int as n 2 * end
fn main -> int as 1 2 funcall end
```

Empilez l'adresse de la fonction en dernier :

```thrust
fn double int n -> int as n 2 * end
fn main -> int as 1 addrof double funcall end
```

## E0710: opérateur générique qui ne trouve pas ses types

Les types de `operator[T]` viennent de ses opérandes, à chaque emploi. Un opérande nomme une struct ou une union générique, comme `Box[T]` ou `ptr List[T]` : un opérateur sur `T` seul prendrait tous les types. Chaque paramètre de type est dans le type d'un opérande.

```thrust
struct Box[T] T value end
operator[T,U] ~ Box[T] a -> U as a.value @U end
fn main -> int as 0 end
```

Gardez les paramètres que les opérandes donnent :

```thrust
struct Box[T] T value end
operator[T] ~ Box[T] a -> T as a.value end
fn main -> int as 0 end
```
