# Préprocesseur

Les directives commencent une ligne par `#` et s'exécutent pendant la lecture du fichier.

## Conditions

```text
#if <expression>
#elif <expression>
#ifdef <nom>    #ifndef <nom>
#elifdef <nom>  #elifndef <nom>
#else
#end
```

`#if` évalue une expression compile-time. `#ifdef` teste si un nom est défini : un nom donné avec `-D`, une constante, une fonction, une macro, un binding, un énumérateur, etc. `#error "message"` arrête la compilation et `#warning "message"` affiche un avertissement.

@example preprocessor

## Noms prédéfinis

| Nom | Valeur |
| --- | --- |
| `ARCH` | L'architecture : `"x64"`, `"x86"`, `"aarch64"`, `"riscv64"`… |
| `OS` | Le système : `"linux"`, `"macos"`, `"windows"`… |
| `TARGET` | Le nom de la cible, par exemple `"linux-x64"`. |
| `BITS` | 32 ou 64. |
| `LIBRARY`, `SHARED` | Si une bibliothèque est construite. |
| `LIBC` | `true` sur les cibles autres que Linux. |
| `ENTRY` | Le nom de la fonction d'entrée. |
| `OPTIMIZE` | Le niveau, par exemple `"O2"`. |
| `DEBUG` | Si `-debug` est donné. |
| `CROSS` | Si la cible n'est pas la machine qui lance le compilateur. |
| `VERSION_MAJOR`, `VERSION_MINOR`, `VERSION_PATCH` | La version du compilateur. |

## Pragmas

Un pragma s'applique à la déclaration qui le suit.

| Pragma | Effet |
| --- | --- |
| `#pragma deprecated "message"` | Utiliser la fonction, la macro ou la constante affiche un avertissement. |
| `#pragma inline`, `#pragma noinline` | Toujours ou jamais intégrer la fonction. |
| `#pragma export "symbole"` | Exporte la fonction sous ce symbole. |
| `#pragma internal` | N'exporte pas la fonction d'une bibliothèque. |
| `#pragma pack [N]` | Compacte la struct ou l'union suivante. |
| `#pragma link_arg "argument"` | Donne un argument à l'éditeur de liens. |
| `#pragma entry <nom>` | Choisit la fonction d'entrée, sauf si `-e` est donné. |
| `#pragma expansion_limit N` | Change la limite d'expansions pour le fichier courant. |
| `#pragma multiple` | Permet d'inclure le fichier courant plusieurs fois. |
| `#pragma atinit <nom> [priorité]`, `#pragma atexit …` | Exécute une fonction au démarrage ou à la sortie, où qu'il soit écrit, voir plus bas. |
| `#pragma caller_place` | Le dernier paramètre de la fonction, un `str`, n'est pas poussé par les appelants : le compilateur donne la place de chaque appel, `<fichier>:<ligne>:<colonne>`, comme pour `unwrap`. Son adresse ne peut pas être prise. |
| `#pragma noreturn` | La fonction, ou l'`extern`, ne revient jamais : après un appel, la branche accepte toute pile, comme après `ret`. `os::exit` et `check::fail` l'ont. |

@example pragmas

## Démarrage et sortie

`#pragma atinit <fonction> [priorité]` exécute une fonction avant la fonction d'entrée, et `#pragma atexit <fonction> [priorité]` en exécute une quand le programme se termine : quand la fonction d'entrée rend la main, ou quand le programme appelle `thrust::fini`.

@example atexit

- Le pragma peut être n'importe où, même avant la fonction. Son nom est trouvé comme le trouverait un appel à cet endroit : une fonction `private` du namespace marche, et une fonction générique prend ses types, comme `flush[int]`.
- La fonction a la signature `fn <nom> as`, et chaque pragma l'enregistre une fois.
- La priorité est un nombre ou une constante entière de 0 à 65535, et 65535 sans priorité. Les fonctions d'`atinit` passent de la plus petite priorité à la plus grande, celles d'`atexit` de la plus grande à la plus petite. À priorité égale, `atinit` suit l'ordre des pragmas et `atexit` l'ordre inverse, comme en C avec `__attribute__((constructor))` et `destructor`.
- Chaque fonction d'`atexit` s'exécute une fois, même quand `thrust::fini` est rappelée, par exemple par l'une d'elles. Un programme qui s'arrête sur une erreur, comme `unwrap` sur un `none` ou un `assert` raté, ne les exécute pas.
- Les fonctions vont dans les tables `.init_array` et `.fini_array` du programme. Un exécutable Linux les exécute comme la bibliothèque C, avec les constructeurs et les destructeurs des objets C donnés à l'éditeur de liens. Dans une bibliothèque, c'est le programme qui la charge qui les exécute, et `thrust::fini` exécute celles de la bibliothèque.
