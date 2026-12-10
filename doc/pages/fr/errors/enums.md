# Enums

Les erreurs des enums et des flags, voir [Enums](enums).

## E0601: type d'enum invalide

Un enum s'écrit `enum <type entier> <nom> ... end`. Son type est un type entier, ou `any` pour `uint`.

```thrust
enum float64 Level LOW HIGH end
fn main -> int as 0 end
```

Utilisez un type entier :

```thrust
enum uint8 Level LOW HIGH end
fn main -> int as 0 end
```

## E0602: nom d'énumérateur invalide

Les énumérateurs sont des noms, chacun suivi au besoin de `const <valeur> end`.

```thrust
enum uint8 Color RED 42 end
fn main -> int as 0 end
```

Nommez l'énumérateur, et donnez sa valeur avec `const` :

```thrust
enum uint8 Color RED ANSWER const 42 end end
fn main -> int as 0 end
```

## E0603: énumérateur déclaré deux fois

Les énumérateurs d'un enum ont chacun leur propre nom. Deux énumérateurs peuvent avoir la même valeur.

```thrust
enum uint8 Color RED RED end
fn main -> int as 0 end
```

Renommez l'un d'eux :

```thrust
enum uint8 Color RED GREEN end
fn main -> int as 0 end
```

## E0604: plus aucune valeur libre

Toutes les valeurs du type entier de l'enum sont prises : un enum de flags dans un `uint8` en a 8.

```thrust
enum flag uint8 Bit A B C D E F G H I end
fn main -> int as 0 end
```

Utilisez un type entier plus large :

```thrust
enum flag uint16 Bit A B C D E F G H I end
fn main -> int as 0 end
```

## E0605: enum vide

Un enum a au moins un énumérateur.

```thrust
enum uint8 Empty end
fn main -> int as 0 end
```

Listez ses énumérateurs :

```thrust
enum uint8 Answer NO YES end
fn main -> int as 0 end
```

## E0606: valeur d'énumérateur invalide

La valeur d'un énumérateur est un entier connu à la compilation, qui tient dans le type entier de l'enum.

```thrust
enum uint8 Level LOW HIGH const 300 end end
fn main -> int as 0 end
```

Utilisez une valeur qui tient, ou un type plus large :

```thrust
enum uint16 Level LOW HIGH const 300 end end
fn main -> int as 0 end
```

## E0607: flag qui n'est pas une puissance de deux

Chaque flag est un bit : sa valeur est donc une puissance de deux. Les combinaisons de flags vont dans des constantes.

```thrust
enum flag uint8 Mode READ WRITE BOTH const 3 end end
fn main -> int as 0 end
```

Combinez les flags dans un `const` :

```thrust
enum flag uint8 Mode READ WRITE end
const BOTH Mode::READ Mode::WRITE | end
fn main -> int as 0 end
```

## E0608: énumérateur inconnu

L'enum n'a pas d'énumérateur de ce nom. Le compilateur propose le plus proche.

```thrust
enum uint8 Color RED GREEN end
fn main -> int as Color::GREN _ 0 end
```

Corrigez le nom :

```thrust
enum uint8 Color RED GREEN end
fn main -> int as Color::GREEN _ 0 end
```

## W0601: flags signés

Les flags sont des bits : le type entier d'un enum de flags est donc non signé. Un type signé est remplacé par le type non signé de même largeur.

```thrust
enum flag int8 Mode READ WRITE end
fn main -> int as 0 end
```

Utilisez un type non signé :

```thrust
enum flag uint8 Mode READ WRITE end
fn main -> int as 0 end
```
