# Macros, constantes et fonctions

## Macros

```text
define <nom> <mots> end
```

Une macro est remplacée par ses mots là où elle est utilisée. Les macros peuvent utiliser d'autres macros, et les expansions sont limitées (1000 par défaut, voir `-E` et `#pragma expansion_limit`) pour qu'une macro récursive soit signalée au lieu de boucler.

@example macros

## Constantes

```text
const <nom> <expression compile-time> end
```

L'expression est évaluée pendant la compilation et doit laisser exactement une valeur : un entier, un flottant, un `bool`, un pointeur ou une `str`. Voir [Compilation](compile-time) pour ce qu'elle peut utiliser.

`offset` et `reset` numérotent des constantes : `n offset` donne la valeur d'un compteur puis lui ajoute `n`, et `reset` donne le compteur et le remet à 0.

@example constants

## Fonctions

```text
fn <nom> <type> <paramètre> … [-> <type> …] as <corps> end
```

Les paramètres sont pris sur la pile dans l'ordre : le dernier paramètre est le sommet de la pile. Dans le corps, le nom d'un paramètre empile sa valeur. Le corps doit laisser les résultats, eux aussi dans l'ordre, le dernier au sommet. Les appels convertissent les arguments et les résultats avec les conversions implicites décrites dans [Types](types).

@example functions

- `main`, de signature `fn main -> int as`, est le point d'entrée, et son résultat est le code de sortie. `-e` ou `#pragma entry` choisissent une autre fonction.
- `#pragma atinit` et `#pragma atexit` exécutent des fonctions avant `main` et quand le programme se termine, voir [Préprocesseur](preprocessor#démarrage-et-sortie).
- `addrof <paramètre>` donne l'adresse d'une copie du paramètre, voir [Mémoire](memory).
- Les fonctions utilisent l'ABI C : elles peuvent être appelées depuis le C et appeler du C.

## Fonctions externes

```text
extern <nom> <type> … [-> <type> …] end
```

déclare une fonction définie ailleurs, en C ou dans une bibliothèque donnée avec `-z` ou `#pragma link_arg`. Elle s'appelle comme n'importe quelle fonction, et `addrof` donne son adresse.

## Inclusions

`addin "nom"` inclut le fichier `nom.thrt`, une seule fois même s'il est inclus plusieurs fois (`#pragma multiple` dans un fichier permet de l'inclure à nouveau). Un nom qui commence par `.` est relatif au fichier courant, par exemple `addin "./parts/math"`. Les autres noms sont cherchés dans les dossiers donnés avec `-I`.
