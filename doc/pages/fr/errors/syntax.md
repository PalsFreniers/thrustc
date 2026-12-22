# Syntaxe et blocs

Les erreurs de structure du code : blocs, branches, boucles et signatures, voir [Syntaxe](syntax), [Contrôle de flux](control-flow) et [Macros, constantes et fonctions](definitions).

## E0201: bloc ou définition non fermé

Chaque bloc se termine par `end` : fonctions, branches, boucles, bindings et `at`, tout comme les définitions de macros, de constantes, de structs, d'unions, d'enums, d'allocs et de types de fonction. Le fichier s'est terminé alors que l'un d'eux était encore ouvert.

```thrust
fn main -> int as 0
```

Fermez le bloc :

```thrust
fn main -> int as 0 end
```

## E0202: mot inattendu

Une construction attendait ici un certain genre de mot, comme un nom ou une chaîne, et a trouvé un autre genre de mot ou la fin du fichier.

```thrust
fn 42 as end
fn main -> int as 0 end
```

Écrivez le mot attendu, ici un nom :

```thrust
fn answer as end
fn main -> int as answer 0 end
```

## E0203: déclaration dans une fonction

`fn`, `define`, `const`, `struct`, `union`, `enum`, `type`, `alias`, `extern`, `operator` et `addin` déclarent des noms pour tout le programme, ils ne peuvent pas apparaître dans le corps d'une fonction.

```thrust
fn main -> int as
  const LIMIT 10 end
  0
end
```

Déclarez-le hors de la fonction :

```thrust
const LIMIT 10 end
fn main -> int as 0 end
```

## E0204: code qui demande une fonction

`ret`, `let` et `peek` n'existent que dans le corps d'une fonction.

```thrust
ret
fn main -> int as 0 end
```

Placez-les dans une fonction :

```thrust
fn main -> int as 0 ret end
```

## E0205: mot-clé mal placé

Certains mots-clés n'ont de sens que dans une construction : `in` termine les noms de `let` et `peek`, `as` et `->` appartiennent aux signatures et aux alias, `strict` à `operator`, `offset` et `reset` aux expressions de compilation.

```thrust
fn main -> int as 1 in _ 0 end
```

Utilisez le mot-clé dans sa construction :

```thrust
fn main -> int as 1 let int one in one end _ 0 end
```

## E0206: go sans condition

`go` termine la condition de `if`, `elif` ou `during` et commence le corps exécuté quand la condition est vraie.

```thrust
fn main -> int as true go end 0 end
```

Commencez la condition par `if`, `elif` ou `during` :

```thrust
fn main -> int as if true go end 0 end
```

## E0207: branche sans bloc go

`elif` et `else` continuent un `if` dont la condition a un `go`.

```thrust
fn main -> int as else end 0 end
```

Écrivez la branche entière :

```thrust
fn main -> int as if true go else end 0 end
```

## E0208: end sans bloc

Le `end` ne correspond à aucun bloc ouvert. Souvent, un `end` précédent a fermé le bloc trop tôt.

```thrust
fn main -> int as 0 end end
```

Retirez le `end` en trop :

```thrust
fn main -> int as 0 end
```

## E0209: condition sans go

La condition de `if`, `elif` et `during` se termine par `go`, puis vient le corps. Ici, le bloc s'est terminé sans `go`.

```thrust
fn main -> int as if true end 0 end
```

Ajoutez `go` après la condition :

```thrust
fn main -> int as if true go end 0 end
```

## E0210: condition qui n'est pas un bool

`go` prend la valeur au sommet de la pile comme condition : ce doit être un `bool`. Il n'y a pas de test implicite contre zéro.

```thrust
fn main -> int as if 1 go end 0 end
```

Comparez la valeur :

```thrust
fn main -> int as if 1 0 != go end 0 end
```

## E0211: as manquant

`type` et `alias` nomment un type avec `as` : `alias <type> as <nom>`.

```thrust
alias int Meters
fn main -> int as 0 end
```

Écrivez `as` avant le nom :

```thrust
alias int as Meters
fn main -> int as 0 end
```

## E0212: signature inachevée

La signature d'une fonction se termine par `as`, celle d'un `extern` par `end`. Le fichier s'est terminé avant.

```thrust
fn main -> int
```

Terminez la signature et écrivez le corps :

```thrust
fn main -> int as 0 end
```

## E0213: signature invalide

Une signature liste les paramètres typés, puis `->` et les types des résultats, puis `as`. `->` apparaît au plus une fois et aucun autre mot-clé n'est permis.

```thrust
fn pair -> int -> int as 1 2 end
fn main -> int as 0 end
```

Listez tous les résultats après un seul `->` :

```thrust
fn pair -> int int as 1 2 end
fn main -> int as pair + end
```

## E0214: nom de fonction invalide

Le nom d'une fonction devient un symbole de l'exécutable : il est fait de lettres, de chiffres et de `_`.

```thrust
fn parse-line as end
fn main -> int as 0 end
```

Renommez la fonction :

```thrust
fn parse_line as end
fn main -> int as parse_line 0 end
```

## E0215: bloc asm invalide

Dans une fonction, `asm` liste ses valeurs, `as`, puis les lignes d'assembleur en chaînes, et `end`. Hors d'une fonction, il ne contient que des chaînes.

```thrust
fn answer -> int as asm -> int as 42 end end
fn main -> int as answer end
```

Écrivez l'instruction dans une chaîne, et le résultat `{ret}` :

```thrust
fn answer -> int as asm -> int as "mov {ret}, 42" end end
fn main -> int as answer end
```

## E0216: nom invalide dans asm

Chaque valeur d'un `asm` a son propre nom, et `{nom}` dans le texte en désigne une. Un résultat sans nom s'appelle `ret`.

```thrust
fn add4 int x -> int as x asm int x -> int as "mov {ret}, {y}" "add {ret}, 4" end end
fn main -> int as 1 add4 end
```

Nommez une valeur du bloc :

```thrust
fn add4 int x -> int as x asm int x -> int as "mov {ret}, {x}" "add {ret}, 4" end end
fn main -> int as 1 add4 end
```

## E0217: valeur d'asm invalide

Une valeur d'`asm` va dans un registre : c'est un entier, un `bool` ou un pointeur.

```thrust
struct Pair int a int b end
fn first Pair p -> int as p asm Pair p -> int as "mov {ret}, 0" end end
fn main -> int as 1 2 @Pair first end
```

Passez les membres un par un :

```thrust
struct Pair int a int b end
fn first Pair p -> int as p.a asm int a -> int as "mov {ret}, {a}" end end
fn main -> int as 1 2 @Pair first end
```
