# Fonctions variadiques

Une fonction prend un nombre quelconque de valeurs de tous types par un paramètre de type `va_list`, placé n'importe où parmi ses paramètres. Le `va_list` garde le type de chaque valeur, et la fonction le demande avant de la lire.

@example variadics

## Faire un va_list

```text
va_init <mots> end
```

pousse un `va_list` des valeurs que les mots laissent au-dessus de la pile où le bloc a commencé. Le bloc peut prendre des valeurs d'en dessous, comme `x va_init dup end`, qui met une copie de `x` dans la liste. Une struct, `str` compris, est une seule valeur et doit être entière au-dessus du début ([E0415](errors/stack)). `va_init end` est une liste vide.

Les valeurs sont copiées dans le cadre de la fonction qui exécute `va_init`, comme un `alloc` local : le `va_list` peut être donné aux fonctions qu'elle appelle, mais ni rendu ni gardé après la fin de cette fonction. Un `va_init` dans une boucle utilise la même mémoire à chaque tour.

## Lire un va_list

`va_list` a six méthodes, intégrées au langage. L'indice d'une valeur est sous le `va_list`, qui est au sommet comme pour toute méthode :

| Mot | Pile | Effet |
| --- | --- | --- |
| `:len` | `va_list -> uint` | Le nombre de valeurs. |
| `:type` | `indice va_list -> uint64` | Le `typeid` de la valeur. |
| `:type_name` | `indice va_list -> str` | Le nom de son type, comme `geo::Point`. |
| `:is[T]` | `indice va_list -> bool` | Si la valeur est un `T`. |
| `:get[T]` | `indice va_list -> T` | La valeur, qui doit être un `T`. |
| `:as[M]` | `indice va_list -> Option[M]` | La valeur comme valeur du model `M` quand son type le satisfait, sinon `none`, voir [Models](models). |

Le type entre crochets s'écrit sans espace, un pointeur en `ptr(T)` (voir [Génériques](generics)). L'indice est vérifié : hors des valeurs, le programme s'arrête comme pour un indice hors d'un tableau. `:get` vérifie aussi le type : sous Linux, s'il diffère, le programme écrit `<fichier>:<ligne>:<colonne>: value 0 of the va_list is a float64, not an int` sur la sortie d'erreur après les fonctions de `#pragma atexit`, et sort avec le code 101. Sans système, les deux s'arrêtent sur une instruction invalide.

## typeid

`typeid <type>` pousse un `uint64` qui nomme le type : le hachage FNV-1a de son nom complet, comme `int`, `geo::Point`, `ptr int` ou `Box[int]`. Il est connu à la compilation, donc `const` et `static_assert` peuvent s'en servir, et il est le même dans toutes les compilations : une bibliothèque compilée à part lit le `va_list` d'un programme. Un `alias` a le `typeid` de son type, un `type` a le sien. `int64` est le même type que `int` sur les cibles 64 bits, donc son `typeid` y est celui de `int`.

Un `va_list` est une valeur de thrust, pas le `va_list` du C : une fonction `extern` écrite en thrust le prend tel quel.

## Cva_list

`va_rebind` prend un `va_list` et pousse un `Cva_list`, le `va_list` du C, pour les fonctions C qui en prennent un, comme `vprintf` ou `vsnprintf` :

```thrust
extern vsnprintf ptr buffer uint size ptr format Cva_list args -> int32 end
```

Les valeurs sont données comme une fonction C les lit après `...` avec `va_arg` : un entier de moins de 32 bits ou un `bool` devient un `int` du C, un `float32` un `double`, et les structs et unions passent par valeur, ou par leur adresse là où l'ABI C de la cible le demande (au-delà de 16 octets sur aarch64 et riscv64, de 8 sur riscv32). Un `Cva_list` est opaque, thrust ne le lit pas. Il vit aussi longtemps que son `va_list`, et une fonction C l'épuise : chaque `va_rebind` repart de la première valeur, donc l'écrire une fois par appel.

`Cva_list` sert seulement aux fonctions qui ne viennent pas du langage : une fonction de thrust, `extern` comprises, prend le `va_list` lui-même, avec les types de ses valeurs. `va_rebind` connaît le `va_list` du C de Linux, des BSD, d'Android et des cibles sans système sur x86, x64, aarch64 et riscv, et de macOS sur x64 ([E0417](errors/stack)). Il appelle `std::crt::c_va_list`, que `std/crt` donne aux programmes qui ont un système ; sans système, écrire `addin "std/crt/rebind"` ([E0418](errors/stack)).
