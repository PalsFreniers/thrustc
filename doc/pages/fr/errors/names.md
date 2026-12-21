# Définitions et noms

Les erreurs des noms que le code déclare et utilise : mots, types, paramètres, bindings et inclusions, voir [Macros, constantes et fonctions](definitions), [Bindings](bindings) et [Types](types).

## E0301: mot inconnu

Le mot n'est ni une fonction, ni une macro, ni une constante, ni un alloc, ni un binding, ni un énumérateur, ni un intrinsèque, ni un mot-clé connu à cet endroit. Un nom doit être déclaré avant le code qui l'utilise, et un binding n'existe que jusqu'au `end` de son `let` ou `peek`. Le compilateur propose le nom connu le plus proche.

```thrust
fn answer -> int as 42 end
fn main -> int as answr end
```

Corrigez le nom, ou déclarez-le avant cet endroit :

```thrust
fn answer -> int as 42 end
fn main -> int as answer end
```

## E0302: type inconnu

Le nom n'est ni un type de base, ni un type déclaré avec `struct`, `union`, `enum`, `type` ou `alias` avant cet endroit. Le compilateur propose le type connu le plus proche.

```thrust
fn twice integer x -> int as x 2 * end
fn main -> int as 0 end
```

Corrigez le nom du type :

```thrust
fn twice int x -> int as x 2 * end
fn main -> int as 0 twice end
```

## E0303: nom qui n'est pas un type

Un type était attendu, et le nom est déclaré comme autre chose, par exemple une constante ou une fonction.

```thrust
const LIMIT 10 end
fn check LIMIT x as end
fn main -> int as 0 end
```

Utilisez un type :

```thrust
const LIMIT 10 end
fn check int x as end
fn main -> int as LIMIT check 0 end
```

## E0304: type manquant

`type`, `alias` et les assertions de type attendent un nom de type à cet endroit.

```thrust
alias 42 as Number
fn main -> int as 0 end
```

Écrivez un type :

```thrust
alias int as Number
fn main -> int as 0 end
```

## E0305: nom défini deux fois

Un nom a une seule définition dans tout le programme. Un paramètre ou un binding peut masquer un nom déclaré hors de la fonction, avec l'avertissement W0301, mais pas un autre paramètre ou binding déclaré avec lui.

```thrust
const LIMIT 10 end
const LIMIT 20 end
fn main -> int as 0 end
```

Retirez l'une des définitions, ou renommez-la :

```thrust
const LIMIT 10 end
const MAXIMUM 20 end
fn main -> int as 0 end
```

## E0306: intrinsèque redéfini

Les mots intrinsèques, comme `dup`, `+` ou `syscall`, font partie du langage : aucune définition ne peut prendre leur nom.

```thrust
fn dup as end
fn main -> int as 0 end
```

Choisissez un autre nom :

```thrust
fn duplicate as end
fn main -> int as duplicate 0 end
```

## E0307: paramètre ou binding déclaré deux fois

Les paramètres d'une fonction, et les noms d'un `let` ou d'un `peek`, ont chacun leur propre nom.

```thrust
fn add int a int a -> int as a a + end
fn main -> int as 0 end
```

Renommez l'un d'eux :

```thrust
fn add int a int b -> int as a b + end
fn main -> int as 1 2 add end
```

## E0308: fichier inclus introuvable

`addin "nom"` inclut `nom.thrt`. Un nom qui commence par `.` est relatif au fichier qui l'inclut, les autres sont cherchés dans les répertoires donnés avec `-I`, puis dans la bibliothèque standard (voir [Ligne de commande](cli)). La note liste les répertoires parcourus.

```thrust
addin "./missing"
fn main -> int as 0 end
```

Corrigez le chemin, ou donnez son répertoire avec `-I`. Ici, le fichier n'est pas nécessaire :

```thrust
fn main -> int as 0 end
```

## E0309: bindings invalides

`let` et `peek` listent les bindings, chacun écrit `<type> <nom>` ou `any <nom>`, puis `in`. Il y a au moins un binding, et leurs noms ne contiennent pas de `.`.

```thrust
fn main -> int as 1 let int a 0 end
```

Terminez les bindings par `in`, puis écrivez le code qui les utilise :

```thrust
fn main -> int as 1 let int a in a end end
```

## E0310: addrof invalide

`addrof` empile l'adresse d'un paramètre, d'un binding typé, d'un membre comme `p.x`, ou d'une fonction. Les constantes et les macros n'ont pas d'adresse.

```thrust
const LIMIT 10 end
fn main -> int as addrof LIMIT _ 0 end
```

Prenez l'adresse de quelque chose de stocké, par exemple un binding :

```thrust
fn main -> int as 10 let int limit in addrof limit _ end 0 end
```

## E0311: espace de noms inconnu

`use` nomme un espace de noms déclaré avant lui.

```thrust
use geo
fn main -> int as 0 end
```

Déclarez d'abord l'espace :

```thrust
namespace geo fn zero -> int as 0 end end
use geo
fn main -> int as zero end
```

## E0312: nom privé

Une déclaration `private` n'est visible que dans son espace et dans les espaces qu'il contient.

```thrust
namespace geo private fn square int n -> int as n n * end end
fn main -> int as 3 geo::square end
```

Utilisez-la depuis une fonction de l'espace, ou retirez `private` :

```thrust
namespace geo
  private fn square int n -> int as n n * end
  fn nine -> int as 3 square end
end
fn main -> int as geo::nine end
```

## E0313: nom ambigu

Un nom sans préfixe est trouvé dans deux espaces ouverts par `use`.

```thrust
namespace a fn zero -> int as 0 end end
namespace b fn zero -> int as 0 end end
use a
use b
fn main -> int as zero end
```

Écrivez-le en entier :

```thrust
namespace a fn zero -> int as 0 end end
namespace b fn zero -> int as 0 end end
use a
use b
fn main -> int as a::zero b::zero + end
```

## E0314: déclaration qualifiée

Une déclaration se nomme sans `::` : son espace donne le préfixe. L'alias d'un `use` est aussi un nom sans `::`.

```thrust
const geo::ZERO 0 end
fn main -> int as 0 end
```

Déclarez-la dans l'espace :

```thrust
namespace geo const ZERO 0 end end
fn main -> int as geo::ZERO end
```

## E0315: méthode d'autre chose qu'un type

Une méthode se déclare sur un type, écrit avant `:` ; `fn List[T]:push` veut une struct ou une union générique.

```thrust
const LIMIT 10 end
fn LIMIT:twice int self -> int as self 2 * end
fn main -> int as 0 end
```

Nommez un type :

```thrust
fn int:twice int self -> int as self 2 * end
fn main -> int as 3 int:twice end
```

## E0316: méthode sans receveur

Le dernier paramètre d'une méthode de `Point` est son receveur, un `Point` ou un `ptr Point` : `:nom` trouve la méthode d'après lui, au sommet de la pile.

```thrust
struct Point int x int y end
fn Point:norm int k -> int as k end
fn main -> int as 0 end
```

Terminez les paramètres par le receveur :

```thrust
struct Point int x int y end
fn Point:norm int k Point self -> int as self.x k * end
fn main -> int as 0 end
```

## E0317: mot retiré du langage

`#c`, le nombre d'arguments, a été retiré : `#v` est l'`array str` des arguments, le nom du programme en premier.

```thrust
fn main -> int as #c end
```

Prendre la longueur de `#v` :

```thrust
fn main -> int as #v.len @int end
```

## E0318: type qui ne satisfait pas son model

Un type qui écrit `is <model>` doit avoir chaque méthode du model, avec la même signature et un pointeur vers le type comme receveur ; `is` ne nomme que des models. La vérification se fait une fois tout le programme lu, pour chaque instance d'un type générique.

```thrust
model Shape has fn area -> float64 end end
struct Square is Shape float64 side end
fn Square:area Square self -> float64 as self.side dup * end
fn main -> int as 0 end
```

Prenez le receveur par son adresse :

```thrust
model Shape has fn area -> float64 end end
struct Square is Shape float64 side end
fn Square:area ptr Square self -> float64 as self ,Square.side dup * end
fn main -> int as 0 end
```

## E0319: valeur qui ne peut pas être un model

`@<model>` prend l'adresse d'une valeur dont le type a chaque méthode du model, avec la même signature et un pointeur vers le type comme receveur, que le type écrive `is` ou non.

```thrust
model Shape has fn area -> float64 end end
struct Square float64 side end
fn main -> int as alloc Square square 1 end square @Shape _ _ 0 end
```

Déclarez les méthodes du model pour le type :

```thrust
model Shape has fn area -> float64 end end
struct Square float64 side end
fn Square:area ptr Square self -> float64 as self ,Square.side dup * end
fn main -> int as alloc Square square 1 end square @Shape _ _ 0 end
```

## E0320: méthode d'un model intégrée au langage

Une valeur d'un model a `:type` et `:type_name`, ceux du type de sa valeur : un model ne peut pas déclarer de méthodes de ces noms.

```thrust
model Named has fn type_name -> str end end
fn main -> int as 0 end
```

Choisissez un autre nom :

```thrust
model Named has fn name -> str end end
fn main -> int as 0 end
```

## E0321: type qu'un paramètre de type ne prend pas

Un paramètre de type qui veut un model ne prend que les types qui le satisfont, ce qui est vérifié pour chaque instance une fois le programme lu.

```thrust
model Ordered has fn less Self other -> bool end end
fn smaller[T is Ordered] T a T b -> T as a end
fn main -> int as true false smaller[bool] _ 0 end
```

Déclarer les méthodes du model pour le type, ou donner un autre type :

```thrust
model Ordered has fn less Self other -> bool end end
fn int:less int other ptr int self -> bool as self , other < end
fn smaller[T is Ordered] T a T b -> T as a end
fn main -> int as 1 2 smaller[int] _ 0 end
```

## E0322: méthode d'un model qui prend un `Self`

Une valeur d'un model ne connaît pas le type de sa valeur : elle ne peut donc pas appeler une méthode qui prend ou rend un `Self`.

```thrust
model Ordered has fn less Self other -> bool end end
fn int:less int other ptr int self -> bool as self , other < end
fn main -> int as alloc int a 1 end a @Ordered let Ordered o in 2 o :less _ end 0 end
```

L'appeler sur une valeur du type, ou dans une fonction générique dont le paramètre de type veut le model :

```thrust
model Ordered has fn less Self other -> bool end end
fn int:less int other ptr int self -> bool as self , other < end
fn main -> int as alloc int a 1 end 2 a :less _ 0 end
```

## W0301: binding qui masque un nom

Un paramètre ou un binding peut avoir le nom d'une fonction, d'une constante ou d'un type déclaré hors de la fonction, mais pas d'une macro : dans sa portée, le nom est le binding. La bibliothèque standard ne donne pas cet avertissement.

```thrust
fn next -> int as 1 end
fn main -> int as 5 let int next in next end end
```

Renommez le binding, ou mettez la fonction dans un namespace et appelez-la par son nom complet :

```thrust
fn next -> int as 1 end
fn main -> int as next 5 let int following in following + end end
```

## W0302: fonction jamais utilisée

Rien n'atteint la fonction : ni appel, ni `addrof`, ni model depuis la fonction d'entrée, les hooks, les fonctions exportées et celles de `#pragma keep`. Elle est vérifiée, mais laissée hors du programme.

```thrust
fn twice int x -> int as x 2 * end
fn main -> int as 0 end
```

Appelez-la, retirez-la, ou gardez-la avec `#pragma keep twice` quand seul un bloc `asm` ou un autre programme l'appelle :

```thrust
fn twice int x -> int as x 2 * end
fn main -> int as 0 twice end
```
