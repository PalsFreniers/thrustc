# Ligne de commande

```text
thrust [OPTIONS] -c [OPTIONS DE COMPILATION] <fichier> [ARGUMENTS DU PROGRAMME]
thrust --target-list
thrust --explain <code>
thrust help
```

Les options de `-c` viennent **avant** le fichier : tout ce qui suit le fichier est donné au programme quand `-r` le lance.

## Options globales

| Option | Effet |
| --- | --- |
| `-I <chemin>` | Ajoute un dossier où `addin` cherche les fichiers. |
| `-D<nom>` | Définit un nom pour `#ifdef` et `#ifndef`. |
| `-E <limite>` | Limite les expansions de macros et d'inclusions (1000 par défaut). |
| `-debug` | Ajoute des informations de débogage, avec les valeurs des bindings. |
| `--target-list` | Affiche les cibles disponibles. |
| `--error-limit <n>` | S'arrête après `n` erreurs (20 par défaut), `0` pour aucune limite. |
| `--explain <code>` | Affiche l'explication d'une erreur ou d'un warning, comme `E0101`, en anglais. |

## Options de compilation

| Option | Effet |
| --- | --- |
| `-r` | Lance le programme après l'avoir compilé. |
| `-o <fichier ou dossier>` | Où écrire l'exécutable. Par défaut, à côté de la source, sans `.thrt`. |
| `-s` | Silencieux : n'affiche pas les étapes de la compilation. |
| `-e <nom>` | Utilise une autre fonction d'entrée que `main`. |
| `--target <cible>` | Compile pour une autre cible. |
| `-O0` … `-O5` | Niveau d'optimisation, `-O0` par défaut. |
| `-Osize`, `-Oz` | Optimise la taille, `-Oz` pour le code le plus petit. |
| `-Ofast` | Le niveau le plus élevé, comme `-O5`. |
| `-static`, `-shared` | Construit une bibliothèque statique ou partagée au lieu d'un exécutable. |
| `-z <arg>` | Donne un argument de plus à l'éditeur de liens. |
| `-cf` | Écrit le graphe de flot de contrôle au format dot, et le convertit en SVG avec `dot` de Graphviz. |
| `--unsafe-arrays` | Retire les vérifications de bornes des tableaux à l'exécution, voir [Structs, unions et tableaux](aggregates). |

## Erreurs et warnings

Le compilateur signale chaque problème trouvé, sous cette forme :

```text
[ERROR E0404] pick.thrt:1:40 => the stack differs between the branches that join here
    1 | fn pick bool c -> int as if c go 1 end end
      |                                        ^~~
[NOTE] pick.thrt:1:40 => on the other path: nothing
[NOTE] pick.thrt:1:40 => on this path: int
[HELP] every branch must leave the same types on the stack, and an `if` without `else` must leave it unchanged
aborting due to 1 previous error
For more information about this error, try `thrust --explain E0404`.
```

- L'étiquette donne la gravité et le code : `[ERROR E0404]`, `[WARNING W0102]`. Viennent ensuite le fichier, la ligne et la colonne, comptées à partir de 1, puis le message.
- La ligne de code suit, avec le mot marqué par `^~~`.
- `[NOTE]` désigne un endroit qui explique le problème, `[HELP]` propose une correction. Ils appartiennent à l'erreur au-dessus d'eux.
- Une erreur arrête la construction : aucun exécutable n'est écrit et le code de sortie est 1. Un warning laisse la construction continuer.
- Après une erreur, le compilateur passe à la fonction ou à la déclaration suivante et continue, pour signaler les autres erreurs. Il s'arrête après `--error-limit` erreurs, 20 par défaut.
- Les diagnostics sont triés par fichier, dans l'ordre où les fichiers ont été lus, puis par position. La dernière ligne les compte, puis renvoie à `--explain` pour leurs codes.
- Les couleurs sont utilisées quand la sortie est un terminal et que la variable `NO_COLOR` n'est pas définie : erreurs en rouge, warnings en jaune, notes en cyan et aides en vert.

Les codes sont expliqués dans [Erreurs](errors), et par `thrust --explain <code>`. Les messages du compilateur sont en anglais.

## Cibles

Les noms ont la forme `<système>-<architecture>`, par exemple `linux-x64`, `linux-aarch64`, `macos-aarch64`, `windows-x64`, `wasm32` ou `elf-riscv32` pour le bare metal. `thrust --target-list` donne la liste complète. `int`, `uint` et les pointeurs ont la taille du mot de la cible : 8 octets sur les cibles 64 bits, 4 octets sur les cibles 32 bits.

Les appels système `call0` … `call6` n'existent que sur les cibles Linux. Sur les autres cibles, un programme parle au système par des fonctions `extern`.

## Bibliothèques

Avec `-static` ou `-shared`, thrust construit une bibliothèque avec l'ABI C et sans point d'entrée. Ses fonctions sont exportées sous leur nom, que `#pragma export` et `#pragma internal` modifient, voir [Préprocesseur](preprocessor).
