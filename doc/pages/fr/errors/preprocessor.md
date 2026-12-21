# Préprocesseur et littéraux

Les erreurs et les warnings des littéraux et des directives, voir [Syntaxe](syntax) et [Préprocesseur](preprocessor).

## E0101: chaîne non fermée

Une chaîne commence à un `"` et finit au `"` suivant qui n'est pas échappé. Une chaîne peut s'étendre sur plusieurs lignes : le fichier s'est donc terminé avant le guillemet fermant.

```thrust
fn main -> int as "hello _ _ 0 end
```

Fermez la chaîne :

```thrust
fn main -> int as "hello" _ _ 0 end
```

## E0102: caractère non fermé

Un caractère commence à un `'` et finit au `'` suivant de la même ligne.

```thrust
fn main -> int as 'a _ 0 end
```

Fermez le caractère :

```thrust
fn main -> int as 'a' _ 0 end
```

## E0103: caractère de plusieurs octets

Un littéral caractère contient un seul octet, sa valeur est le code de cet octet. Un caractère hors de l'ASCII, comme `é`, occupe plusieurs octets en UTF-8.

```thrust
fn main -> int as 'ab' _ 0 end
```

Utilisez une chaîne pour plusieurs octets :

```thrust
fn main -> int as "ab" _ _ 0 end
```

## E0104: littéral hors limites

Un littéral entier est un `int`, ou un `uint` quand il ne tient que dans un `uint`. Ces types ont la largeur des mots de la cible : 64 bits sur `linux-x64`, 32 bits sur `linux-x86`. Aucun littéral ne peut dépasser 64 bits.

```thrust
fn main -> int as 99999999999999999999 _ 0 end
```

Utilisez une valeur qui tient, ou calculez-la :

```thrust
fn main -> int as 9999999999 _ 0 end
```

## E0105: condition non fermée

Chaque `#if`, `#ifdef` et `#ifndef` se termine par un `#end` dans le même fichier.

```thrust
#if BITS 64 =
fn main -> int as 0 end
```

Fermez la condition :

```thrust
#if BITS 64 =
fn main -> int as 0 end
#end
```

## E0106: directive sans #if correspondant

`#elif`, `#else` et `#end` continuent une condition ouverte par `#if`, `#ifdef` ou `#ifndef` dans le même fichier.

```thrust
fn main -> int as 0 end
#end
```

Retirez la directive, ou ouvrez la condition :

```thrust
fn main -> int as 0 end
```

## E0107: branche après #else

`#else` est la dernière branche d'une condition : ni `#elif` ni un second `#else` ne peuvent le suivre.

```thrust
#if BITS 32 =
fn main -> int as 32 end
#else
fn main -> int as 0 end
#elif BITS 16 =
fn main -> int as 16 end
#end
```

Placez les branches `#elif` avant `#else` :

```thrust
#if BITS 32 =
fn main -> int as 32 _ 0 end
#elif BITS 16 =
fn main -> int as 16 _ 0 end
#else
fn main -> int as 0 end
#end
```

## E0108: directive sans nom

`#ifdef`, `#ifndef`, `#elifdef` et `#elifndef` testent si un nom est défini, ils ont besoin de ce nom.

```thrust
#ifdef 42
#end
fn main -> int as 0 end
```

Donnez le nom à tester :

```thrust
#ifdef FAST
#end
fn main -> int as 0 end
```

## E0109: mot inattendu après une directive

`#ifdef` et ses variantes prennent un seul nom, et `#else` et `#end` sont seuls sur leur ligne.

```thrust
#ifdef FAST SMALL
#end
fn main -> int as 0 end
```

Imbriquez les conditions pour tester plusieurs noms :

```thrust
#ifdef FAST
#ifdef SMALL
#end
#end
fn main -> int as 0 end
```

## E0110: condition sans expression

`#if` et `#elif` évaluent l'expression de compilation écrite après eux, sur la même ligne.

```thrust
#if
#end
fn main -> int as 0 end
```

Écrivez la condition :

```thrust
#if BITS 64 =
#end
fn main -> int as 0 end
```

## E0111: mot inattendu dans une condition

L'expression de `#if` et `#elif` se termine avec sa ligne, ou plus tôt avec un `end`. Les mots après ce `end` ne font pas partie de la condition.

```thrust
#if BITS 64 = end true
#end
fn main -> int as 0 end
```

Retirez les mots après `end`, et combinez les conditions avec `&` et `|` :

```thrust
#if BITS 64 = true &
#end
fn main -> int as 0 end
```

## E0112: condition qui n'est pas un bool

L'expression de `#if` et `#elif` doit donner un `bool`. Il n'y a pas de comparaison implicite avec zéro.

```thrust
#if BITS
#end
fn main -> int as 0 end
```

Comparez la valeur :

```thrust
#if BITS 0 !=
#end
fn main -> int as 0 end
```

## E0113: directive #error

`#error "message"` arrête la compilation avec ce message. Elle se place dans une condition, pour refuser une configuration.

```thrust
#error "this program needs a 64 bit target"
fn main -> int as 0 end
```

Placez-la dans la branche qui ne doit pas être compilée :

```thrust
#if BITS 64 !=
#error "this program needs a 64 bit target"
#end
fn main -> int as 0 end
```

## E0114: directive sans chaîne

`#error` et `#warning` prennent une seule chaîne, leur message.

```thrust
#error not supported
fn main -> int as 0 end
```

Écrivez le message entre guillemets, en général dans une condition :

```thrust
#if BITS 16 =
#error "not supported"
#end
fn main -> int as 0 end
```

## E0115: pragma sans nom

`#pragma` est suivi du nom d'un pragma : `multiple`, `deprecated`, `link_arg`, `inline`, `noinline`, `export`, `internal`, `pack`, `expansion_limit` ou `entry`.

```thrust
#pragma 4
fn main -> int as 0 end
```

Nommez le pragma :

```thrust
#pragma inline
fn main -> int as 0 end
```

## E0116: mauvais arguments pour un pragma

Chaque pragma a une forme fixe, voir [Préprocesseur](preprocessor) : `#pragma inline` ne prend rien, `#pragma deprecated` prend une chaîne, `#pragma pack` un nombre facultatif.

```thrust
#pragma inline always
fn main -> int as 0 end
```

Écrivez le pragma dans sa forme :

```thrust
#pragma inline
fn main -> int as 0 end
```

## E0117: pragmas contradictoires

Une fonction ne peut pas être à la fois toujours et jamais inlinée.

```thrust
#pragma inline
#pragma noinline
fn twice int n -> int as n 2 * end
fn main -> int as 1 twice _ 0 end
```

Gardez l'un des deux :

```thrust
#pragma inline
fn twice int n -> int as n 2 * end
fn main -> int as 1 twice _ 0 end
```

## E0118: nom de symbole invalide

Le symbole de `#pragma export` est le nom que voit l'éditeur de liens. Il est fait de lettres, de chiffres, de `_`, de `.` et de `$`, et il n'est pas vide.

```thrust
#pragma export "add-numbers"
fn add int a int b -> int as a b + end
fn main -> int as 1 2 add _ 0 end
```

Utilisez un symbole valide :

```thrust
#pragma export "add_numbers"
fn add int a int b -> int as a b + end
fn main -> int as 1 2 add _ 0 end
```

## E0119: alignement invalide pour #pragma pack

Les membres d'une struct compactée sont alignés sur au plus 1, 2, 4, 8 ou 16 octets.

```thrust
#pragma pack 3
struct Pair int8 a int b end
fn main -> int as 0 end
```

Utilisez l'un de ces alignements :

```thrust
#pragma pack 4
struct Pair int8 a int b end
fn main -> int as 0 end
```

## E0120: limite d'expansion invalide

La limite de `#pragma expansion_limit` compte la profondeur d'imbrication des macros et des inclusions. C'est un nombre de 1 à 2147483647.

```thrust
#pragma expansion_limit 0
fn main -> int as 0 end
```

Utilisez une limite positive :

```thrust
#pragma expansion_limit 100
fn main -> int as 0 end
```

## E0121: limite d'expansion dépassée

Une macro qui s'utilise elle-même, ou une inclusion qui s'inclut de nouveau, ne s'arrête jamais. Le compilateur s'arrête quand l'imbrication atteint la limite, 1000 par défaut.

```thrust
define countdown countdown end
fn main -> int as countdown 0 end
```

Supprimez la récursion. Si une imbrication profonde est voulue, augmentez la limite avec `#pragma expansion_limit` ou `-E` :

```thrust
define zero 0 end
fn main -> int as zero end
```

## E0122: commentaire en bloc non fermé

Un commentaire en bloc commence à un mot qui débute par `/*` et finit au `*/` suivant. Les commentaires en bloc ne s'imbriquent pas, donc le fichier s'est terminé avant le `*/`.

```thrust
/* the entry point
fn main -> int as 0 end
```

Fermez le commentaire :

```thrust
/* the entry point */
fn main -> int as 0 end
```

## E0123: priorité invalide

La priorité de `#pragma atinit` et `#pragma atexit` est un nombre ou une constante entière de 0 à 65535. Sans priorité, elle vaut 65535.

```thrust
fn close as end
#pragma atexit close 70000
fn main -> int as 0 end
```

Donnez une priorité dans l'intervalle :

```thrust
fn close as end
#pragma atexit close 100
fn main -> int as 0 end
```

## E0124: caller_place sans place

La fonction de `#pragma caller_place` reçoit la place de ses appels dans son dernier paramètre, qui doit être un `str`.

```thrust
#pragma caller_place
fn trace int n as end
fn main -> int as 1 trace 0 end
```

Ajoutez le paramètre en dernier :

```thrust
#pragma caller_place
fn trace int n str place as end
fn main -> int as 1 trace 0 end
```

## E0125: adresse d'une fonction qui prend la place de ses appels

Un appel par un pointeur de fonction n'a pas de place à donner : une fonction de `#pragma caller_place` n'a donc pas d'adresse.

```thrust
#pragma caller_place
fn trace str place as end
fn main -> int as addrof trace _ 0 end
```

Prenez l'adresse d'une fonction qui l'appelle :

```thrust
#pragma caller_place
fn trace str place as end
fn traced as trace end
fn main -> int as addrof traced _ 0 end
```

## E0126: fonction noreturn qui revient

Une fonction de `#pragma noreturn` doit finir chaque chemin par l'appel d'une autre fonction qui ne revient pas, ou par une boucle qui ne finit jamais.

```thrust
#pragma noreturn
fn stop as end
fn main -> int as 0 end
```

Finissez-la par un appel qui ne revient pas :

```thrust
addin "std/os"
#pragma noreturn
fn stop as 1 std::os::exit end
fn main -> int as if #v.len 1 @uint > go stop end 0 end
```

## W0101: directive #warning

`#warning "message"` affiche ce message comme un warning, la compilation continue.

```thrust
#warning "this code is slow"
fn main -> int as 0 end
```

Placez-la dans une condition, ou retirez-la une fois le problème réglé :

```thrust
#if BITS 16 =
#warning "this code is slow"
#end
fn main -> int as 0 end
```

## W0102: pragma inconnu

Le pragma est ignoré. Le compilateur propose le pragma connu le plus proche.

```thrust
#pragma inlined
fn main -> int as 0 end
```

Utilisez un pragma connu :

```thrust
#pragma inline
fn main -> int as 0 end
```

## W0103: pragmas que la déclaration ne prend pas

`export`, `inline`, `noinline` et `internal` s'appliquent aux fonctions, et `pack` aux structs et aux unions. Les autres sont ignorés.

```thrust
#pragma inline
const LIMIT 10 end
fn main -> int as 0 end
```

Retirez les pragmas qui ne s'appliquent pas :

```thrust
const LIMIT 10 end
fn main -> int as 0 end
```

## W0104: pragmas devant autre chose qu'une déclaration

Un pragma s'applique à la déclaration qui le suit : `fn`, `extern`, `define`, `const` ou `struct`. Devant autre chose, il est ignoré.

```thrust
#pragma inline
alloc int counter 1 end
fn main -> int as 0 end
```

Placez le pragma juste avant sa déclaration :

```thrust
alloc int counter 1 end
#pragma inline
fn main -> int as 0 end
```

## W0105: nom obsolète

La fonction, la macro ou la constante a été déclarée après `#pragma deprecated "message"`. Le warning affiche ce message, qui nomme en général le remplaçant.

```thrust
#pragma deprecated "use add"
fn plus int a int b -> int as a b + end
fn main -> int as 1 2 plus _ 0 end
```

Utilisez le remplaçant :

```thrust
fn add int a int b -> int as a b + end
fn main -> int as 1 2 add _ 0 end
```

## W0106: pragma donné deux fois

Un pragma donné deux fois avant la même déclaration ne change rien la seconde fois ; pour `deprecated`, `export` et `pack`, qui prennent une valeur, c'est le dernier qui compte.

```thrust
#pragma inline
#pragma inline
fn one -> int as 1 end
fn main -> int as one 1 - end
```

Donner chaque pragma une seule fois :

```thrust
#pragma inline
fn one -> int as 1 end
fn main -> int as one 1 - end
```
