# Programme et cibles

Les erreurs du programme dans son ensemble : sa fonction d'entrée, `init`, et ce que la cible permet, voir [Macros, constantes et fonctions](definitions) et [Ligne de commande](cli).

## E0901: pas de fonction d'entrée

Le programme commence par la fonction `main`, ou par celle nommée avec `-e <nom>`. Aucune fonction de ce nom n'est définie.

```thrust
fn start -> int as 0 end
```

Définissez-la, ou nommez la fonction d'entrée avec `-e` :

```thrust
fn main -> int as 0 end
```

## E0902: fonction d'entrée invalide

La fonction d'entrée ne prend pas d'arguments et renvoie un `int`, le code de sortie du programme. La ligne de commande se lit avec `#v`, et l'environnement avec `#e`.

```thrust
fn main as end
```

Donnez-lui la signature `fn main -> int as` :

```thrust
fn main -> int as 0 end
```

## E0903: fonction d'atinit ou d'atexit invalide

`#pragma atinit` et `#pragma atexit` enregistrent une fonction qui s'exécute avant la fonction d'entrée ou quand le programme se termine. Elle ne prend pas d'arguments et ne renvoie rien, et le nom est celui d'une fonction.

```thrust
fn setup -> int as 0 end
#pragma atinit setup
fn main -> int as 0 end
```

Donnez-lui la signature `fn setup as` :

```thrust
fn setup as end
#pragma atinit setup
fn main -> int as 0 end
```

## E0904: appel système hors de Linux

Les intrinsèques `call0` à `call6` font des appels système Linux. Les autres cibles ont d'autres systèmes, atteints par leurs fonctions déclarées avec `extern`.

```thrust
// thrust --target elf-x64
fn main -> int as 60 0 call1 _ 0 end
```

Retirez l'appel système, ou compilez pour une cible Linux :

```thrust
// thrust --target elf-x64
fn main -> int as 0 end
```

## E0905: fonction enregistrée deux fois

Une fonction s'enregistre une fois avec `#pragma atinit`, et une fois avec `#pragma atexit` : elle s'exécute une fois.

```thrust
fn close as end
#pragma atexit close
#pragma atexit close
fn main -> int as 0 end
```

Retirez l'un des pragmas :

```thrust
fn close as end
#pragma atexit close
fn main -> int as 0 end
```

## E0906: nom gardé qui n'est pas une fonction

`#pragma keep` garde une fonction, par le nom qu'un appel utiliserait à cet endroit.

```thrust
const LIMIT 10 end
#pragma keep LIMIT
fn main -> int as 0 end
```

Nommez une fonction :

```thrust
fn limit -> int as 10 end
#pragma keep limit
fn main -> int as 0 end
```
