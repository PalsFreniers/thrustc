# Erreurs

Chaque erreur et chaque warning du compilateur a un code, affiché dans son étiquette :

```text
[ERROR E0101] hello.thrt:3:19 => unclosed string literal
    3 | fn main -> int as "hello
      |                   ^~~~~~
[HELP] close the string with `"`, and write a `"` inside it as `\"`
aborting due to 1 previous error
For more information about this error, try `thrust --explain E0101`.
```

`thrust --explain E0101` affiche l'explication d'un code, avec un exemple et sa correction, en anglais. Les pages ci-dessous donnent les mêmes explications en français, par catégorie : les deux premiers chiffres d'un code sont sa catégorie.

| Codes | Catégorie |
| --- | --- |
| E01xx, W01xx | [Préprocesseur et littéraux](errors/preprocessor) |
| E02xx | [Syntaxe et blocs](errors/syntax) |
| E03xx | [Définitions et noms](errors/names) |
| E04xx | [Pile et types](errors/stack) |
| E05xx, W05xx | [Mémoire et agrégats](errors/memory) |
| E06xx, W06xx | [Enums](errors/enums) |
| E07xx | [Opérateurs et pointeurs de fonction](errors/operators) |
| E08xx, W08xx | [Compilation](errors/compile-time) |
| E09xx | [Programme et cibles](errors/program) |

## Lire un diagnostic

- `[ERROR]` arrête la construction : aucun exécutable n'est produit. Le compilateur lit quand même la suite du fichier pour signaler les autres erreurs, jusqu'à `--error-limit` erreurs (20 par défaut, 0 pour aucune limite).
- `[WARNING]` laisse la construction continuer.
- `[NOTE]` désigne un endroit qui explique l'erreur, par exemple la première définition d'un nom.
- `[HELP]` propose une façon de corriger l'erreur.

Les diagnostics sont triés par fichier et par position. Les couleurs sont utilisées quand la sortie est un terminal, sauf si la variable `NO_COLOR` est définie.
