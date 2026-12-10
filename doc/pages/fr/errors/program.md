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

La fonction d'entrée ne prend pas d'arguments et renvoie un `int`, le code de sortie du programme. La ligne de commande se lit avec `#c` et `#v`.

```thrust
fn main as end
```

Donnez-lui la signature `fn main -> int as` :

```thrust
fn main -> int as 0 end
```

## E0903: fonction init invalide

Une fonction nommée `init` s'exécute avant la fonction d'entrée. Elle ne prend pas d'arguments et ne renvoie rien.

```thrust
fn init -> int as 0 end
fn main -> int as 0 end
```

Donnez-lui la signature `fn init as` :

```thrust
fn init as end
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
