# Syntaxe

Un fichier source est une suite de **mots** séparés par des blancs. Un mot est tout ce qui n'est pas un espace : `+`, `dup`, `->` et `,Body.pos.x` sont des mots uniques. Les mots-clés, comme `if` ou `fn`, sont des mots réservés.

## Commentaires

`//` commence un commentaire qui finit avec la ligne. `/*` commence un commentaire en bloc qui finit au `*/` suivant, éventuellement sur une autre ligne ; les commentaires en bloc ne s'imbriquent pas. Comme `//`, `/*` ne commence un commentaire qu'au début d'un mot.

Le commentaire juste au-dessus d'une déclaration, sans ligne vide entre les deux, la documente : le serveur de langage l'affiche quand la souris passe sur une utilisation du nom, voir [Ligne de commande](cli#serveur-de-langage).

```thrust
/**
 * Adds two numbers.
 * @param a the first one
 */
fn add int a int b -> int as a b + end

// The largest size.
const LIMIT 10 end
```

## Littéraux

@example literals

| Littéral | Type | Remarques |
| --- | --- | --- |
| `42`, `-7` | `int` | `uint` quand la valeur ne tient que dans `uint`, une erreur quand elle ne tient dans aucun des deux. |
| `0x2A`, `0b101`, `0o17`, `0d42` | `int` | Hexadécimal, binaire, octal et décimal. |
| `'a'`, `'\n'` | `int` | Le code du caractère. |
| `1.5`, `2.0`, `1e-3`, `5E4`, `+inf`, `-inf`, `nan` | `float64` | Un flottant a un point, un exposant, ou est l'une des trois valeurs spéciales. |
| `"texte"` | `str` | Une longueur et les octets, voir [Types](types). |
| `"texte"C` | `ptr uint8` | Les octets suivis d'un zéro, pour les fonctions C. |
| `true`, `false` | `bool` | |
| `null` | `ptr` | L'adresse 0. |

Les chaînes et les caractères connaissent les échappements `\n`, `\t`, `\r`, `\a`, `\b`, `\f`, `\v`, `\\`, `\'`, `\"`, `\xHH` et l'octal `\ooo`. Une barre oblique inverse en fin de ligne joint la ligne suivante, et une chaîne peut s'étendre sur plusieurs lignes.

## Mots spéciaux

| Mot | Empile |
| --- | --- |
| `#v` | Les arguments du programme, son nom en premier, en `array str`, voir [crt](library/crt). |
| `#e` | L'environnement du programme, en `array str`. |
| `!?!` | L'emplacement dans la source, `fichier:ligne:colonne`, en `str`. |

## Blocs

Chaque construction qui a un corps finit par `end` : fonctions, macros, constantes, structs, branches, boucles, bindings et `at`. Elles s'imbriquent librement.
