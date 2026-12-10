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

@example pragmas
