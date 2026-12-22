# Pile et types

Les erreurs des valeurs de la pile et de leurs types, voir [La pile](stack), [Contrôle de flux](control-flow) et [Types](types).

## E0401: pas assez de valeurs

Un mot prend ses arguments au sommet de la pile : intrinsèques, fonctions, `let` et `peek`, membres et `funcall`. La pile a moins de valeurs que le mot n'en prend. Chaque fonction commence avec une pile vide, ses paramètres sont liés à des noms.

```thrust
fn main -> int as 1 + end
```

Empilez les valeurs manquantes avant le mot :

```thrust
fn main -> int as 1 2 + end
```

## E0402: types d'opérandes invalides

L'opérateur n'accepte pas ces types. L'arithmétique prend des nombres, les comparaisons des valeurs de types compatibles, `&` et `|` des entiers ou des bools.

```thrust
fn main -> int as 1 true + end
```

Utilisez des valeurs des types que l'opérateur prend :

```thrust
fn main -> int as 1 2 + end
```

## E0403: boucle qui modifie la pile

Le corps de `during` s'exécute un nombre quelconque de fois : la pile doit donc avoir les mêmes types au début de chaque itération. Les notes montrent la pile au début de la boucle et après une itération.

```thrust
fn main -> int as during true go 1 end 0 end
```

Retirez ou stockez les valeurs qu'une itération empile, et gardez les compteurs de la boucle à la même place :

```thrust
fn main -> int as 0 during dup 10 < go 1 + end end
```

## E0404: branches qui laissent des piles différentes

Après un `if`, le code continue avec la pile de la branche exécutée : chaque branche doit donc laisser les mêmes types. Un `if` sans `else` doit laisser la pile comme il l'a trouvée. Les notes montrent la pile sur les deux chemins.

```thrust
fn pick bool c -> int as if c go 1 end end
fn main -> int as 0 end
```

Donnez le même résultat à chaque branche :

```thrust
fn pick bool c -> int as if c go 1 else 2 end end
fn main -> int as true pick end
```

## E0405: argument du mauvais type

La valeur de la pile ne peut pas devenir le type du paramètre. Un entier s'élargit vers un entier plus grand, et une valeur connue se convertit quand elle tient ; les autres conversions demandent un cast.

```thrust
fn half int x -> int as x 2 / end
fn main -> int as true half end
```

Passez une valeur du bon type, ou castez-la si la conversion est voulue :

```thrust
fn half int x -> int as x 2 / end
fn main -> int as 10 half end
```

## E0406: mauvais résultats à la fin d'une fonction

À `end` et à `ret`, la pile doit contenir exactement les résultats de la signature. Les notes montrent d'où viennent les valeurs de la pile.

```thrust
fn main -> int as 1 2 end
```

Retirez les valeurs qui ne sont pas des résultats, avec `_` :

```thrust
fn main -> int as 1 2 _ end
```

## E0407: cast invalide

Un cast convertit une valeur entre entiers, bools, pointeurs et flottants. Un cast vers une struct prend les valeurs de ses membres, dans leur ordre, et `flatout` les redonne. Un flottant ne se convertit que depuis et vers des nombres.

```thrust
fn main -> int as true @float64 _ 0 end
```

Passez par un type que le cast accepte :

```thrust
fn main -> int as 1 @float64 _ 0 end
```

## E0408: valeur qui ne convient pas à un binding

Un binding typé accepte les valeurs qui se convertissent vers son type sans cast. La note montre d'où vient la valeur.

```thrust
fn main -> int as true let int flag in end 0 end
```

Liez la valeur avec son type, ou avec `any` pour garder le type de la pile :

```thrust
fn main -> int as true let bool flag in end 0 end
```

## E0409: flottant utilisé comme entier

Les mots mémoire `.8` à `.64` et les autres mots qui travaillent sur des entiers bruts n'acceptent pas les flottants.

```thrust
alloc any cell 8 end
fn main -> int as 1.5 cell .64 0 end
```

Convertissez le flottant avec un cast :

```thrust
alloc any cell 8 end
fn main -> int as 1.5 @int cell .64 0 end
```

## E0410: code différé qui change la pile

Le code d'un `defer` part d'une pile vide, quoi que contienne son bloc, et doit la laisser vide.

```thrust
fn main -> int as
  defer 1 end
  0
end
```

Jetez ou rangez ce qu'il empile :

```thrust
fn main -> int as
  defer 1 _ end
  0
end
```

## E0411: méthode inconnue

`:nom` appelle une méthode du type au sommet de la pile, qui n'en a aucune de ce nom.

```thrust
struct Point int x int y end
alloc Point p end
fn main -> int as p , :norm end
```

Déclarez la méthode du type :

```thrust
struct Point int x int y end
fn Point:norm Point self -> int as self.x self.y + end
alloc Point p end
fn main -> int as p , :norm end
```

## E0412: receveur de la mauvaise sorte

Une méthode prend son receveur par valeur ou par pointeur, et le sommet de la pile doit être pareil : le compilateur ne le lit ni ne le range pour l'appel.

```thrust
struct Point int x int y end
fn Point:norm Point self -> int as self.x self.y + end
alloc Point p end
fn main -> int as p :norm end
```

Lisez la valeur avec `,`, ou déclarez le receveur `ptr Point` :

```thrust
struct Point int x int y end
fn Point:norm Point self -> int as self.x self.y + end
alloc Point p end
fn main -> int as p , :norm end
```

## E0413: ni une Option ni un Result

`try` et `unwrap` prennent une `std::option::Option` ou un `std::result::Result` de `addin "std/option"` au sommet de la pile.

```thrust
addin "std/option"
use std
fn main -> int as 5 unwrap end
```

Créez-en un avec `std::option::some[T]`, `std::option::none[T]`, `std::result::ok[T,E]` ou `std::result::err[T,E]` :

```thrust
addin "std/option"
use std
fn main -> int as 5 option::some[int] unwrap end
```

## E0414: `try` dans une fonction qui ne peut pas rendre l'échec

`try` rend l'échec : la fonction doit rendre seulement une `std::option::Option` pour une `Option`, ou seulement un `std::result::Result` avec le même type d'erreur pour un `Result`.

```thrust
addin "std/option"
use std
fn first -> int as 5 option::some[int] try end
fn main -> int as first end
```

Rendez une `Option`, ou arrêtez sur un échec avec `unwrap` :

```thrust
addin "std/option"
use std
fn first -> int as 5 option::some[int] unwrap end
fn main -> int as first end
```

## E0416: une méthode de `va_list` avec ou sans type

`:get` et `:is` d'un `va_list` prennent le type de la valeur entre crochets ; `:len`, `:type` et `:type_name` n'en prennent pas, ni les méthodes des autres types.

```thrust
fn main -> int as va_init 5 end let va_list args in 0 args :get _ end 0 end
```

Écrire le type qu'a la valeur :

```thrust
fn main -> int as va_init 5 end let va_list args in 0 args :get[int] _ end 0 end
```

## E0417: `va_rebind` sur une cible qu'il ne connaît pas

`va_rebind` fait le `va_list` du C de Linux, des BSD, d'Android et des cibles sans système sur x86, x64, aarch64 et riscv, et de macOS sur x64. Les systèmes d'Apple sur aarch64 et Windows en ont d'autres.

```thrust
// thrust --target macos-aarch64
fn main -> int as va_init 1 end va_rebind _ 0 end
```

Là, donner les valeurs à une fonction écrite en thrust, qui prend le `va_list` :

```thrust
// thrust --target macos-aarch64
fn count va_list args -> int as args :len @int end
fn main -> int as va_init 1 end count _ 0 end
```

## E0418: `va_rebind` sans `std/crt`

`va_rebind` appelle `std::crt::c_va_list`, que `std/crt` donne aux programmes qui ont un système. Sans système, ou avec `--freestanding`, le programme l'inclut lui-même.

```thrust
// thrust --target elf-x64
fn main -> int as va_init 1 end va_rebind _ 0 end
```

Inclure `std/crt/rebind` :

```thrust
// thrust --target elf-x64
addin "std/crt/rebind"
fn main -> int as va_init 1 end va_rebind _ 0 end
```

## E0419: `flatout` sur une valeur qui n'est pas une struct

`flatout` remplace une struct, une `str` ou un `array` par ses membres. Les autres valeurs n'en ont pas, une union n'a pas de membre fixe, et ceux d'une valeur d'un model lui sont propres.

```thrust
fn main -> int as 5 flatout _ 0 end
```

Utilisez-le sur une struct :

```thrust
struct Point int x int y end
fn main -> int as 3 4 @Point flatout _ _ 0 end
```

## E0420: struct utilisée comme un entier

Les mots de mémoire `.8` à `.64` et les appels système prennent des entiers et des adresses. Une struct, `str` comprise, est une seule valeur de plusieurs membres.

```thrust
alloc any cell 8 end
fn main -> int as "hello" cell .64 0 end
```

Remplacez-la par ses membres avec `flatout`, ici pour garder la longueur :

```thrust
alloc any cell 8 end
fn main -> int as "hello" flatout _ cell .64 0 end
```
