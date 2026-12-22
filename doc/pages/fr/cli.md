# Ligne de commande

```text
thrust [OPTIONS] compile [OPTIONS DE COMPILATION] <fichier> [ARGUMENTS DU PROGRAMME]
thrust [OPTIONS] run [OPTIONS DE COMPILATION] <fichier> [ARGUMENTS DU PROGRAMME]
thrust [OPTIONS] build [--release] [-s] [cible]
thrust [OPTIONS] run [--release] [-s] [cible] [-- ARGUMENTS DU PROGRAMME]
thrust clean [-s]
thrust update [-s] [dépendance]
thrust fetch [-s]
thrust [OPTIONS] test [--release] [-s] [filtre]
thrust new [lib|exe] [--no-git] [-s] <nom>
thrust init [lib|exe] [--no-git] [-s]
thrust --target-list
thrust --explain <code>
thrust [OPTIONS] --lsp [-e <entrée>] [--target <cible>] [--unsafe-arrays] [--freestanding]
thrust help
```

`compile` compile le fichier, et `run` lance aussi le programme une fois construit, comme `compile -r`. `-c` est un autre nom de `compile`. `build`, `run` sans fichier, `clean`, `update`, `fetch` et `test` travaillent sur un projet, que `new` et `init` créent, voir [Projets](projects). Les options de compilation viennent **avant** le fichier : tout ce qui suit le fichier est donné au programme quand il est lancé.

## Options globales

| Option | Effet |
| --- | --- |
| `-I <chemin>` | Ajoute un dossier où `addin` cherche les fichiers. Après eux, `addin` cherche dans la bibliothèque standard : `lib` à côté du compilateur, puis `/usr/lib/thrust`, puis `~/.local/lib/thrust`. |
| `-D<nom>` | Définit un nom pour `#ifdef` et `#ifndef`. |
| `-E <limite>` | Limite les expansions de macros et d'inclusions (1000 par défaut). |
| `-debug` | Ajoute des informations de débogage, avec les valeurs des bindings. |
| `--target-list` | Affiche les cibles disponibles. |
| `--error-limit <n>` | S'arrête après `n` erreurs (20 par défaut), `0` pour aucune limite. |
| `--explain <code>` | Affiche l'explication d'une erreur ou d'un warning, comme `E0101`, en anglais. |
| `--lsp` | Lance le serveur de langage, voir [Serveur de langage](cli#serveur-de-langage). |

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
| `--freestanding` | Retire `std/crt`, le démarrage du programme : le programme définit le sien, voir [crt](library/crt). |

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

## Serveur de langage

`thrust --lsp` est un serveur de langage : un éditeur le lance et lui parle sur son entrée et sa sortie standard, avec le Language Server Protocol. Il offre :

- **les diagnostics** : à chaque modification, le serveur compile le programme à partir du texte de l'éditeur, enregistré ou non, sans le construire, et montre les erreurs et les warnings de chaque fichier avec leurs codes. Un fichier sans `main` peut être une partie d'un programme : le `main` manquant n'y est pas signalé ;
- **aller à la définition**, pour tous les noms : fonctions, macros, constantes, types, bindings, membres, énumérateurs ; sur le chemin d'un `addin`, elle ouvre le fichier ;
- **le survol** : la déclaration du nom telle que le compilateur la voit, avec son effet sur la pile, sa valeur, son type ou sa taille, et le commentaire juste au-dessus de la déclaration, voir [Syntaxe](syntax#commentaires) ; sur `:méthode`, la méthode que choisit le type sur la pile, d'une struct ou d'un model ;
- **la complétion** : les noms visibles au curseur, les mots-clés et les intrinsics, les membres après `nom.` et les énumérateurs après `Enum::` ; après `:`, les méthodes que la valeur au sommet de la pile peut appeler : celles de son type avec le même receveur, une valeur ou un `ptr`, celles de son model, ou celles de `va_list` ; toutes les méthodes, chaque nom une fois avec les types qui l'ont, quand ce type n'est pas connu, après une erreur avant le curseur dans la fonction ; dans le chemin d'un `addin`, les fichiers et dossiers où il est cherché et les dépendances du projet.

Dans un projet, un fichier est vérifié avec les réglages de la cible dont le fichier racine est dans le dossier le plus proche au-dessus de lui, un fichier de `tests/` comme `thrust test` le construit, et les autres avec les dossiers de toutes les cibles ; les dépendances du projet sont trouvées aussi, voir [Projets](projects). Le serveur n'utilise pas le réseau : une dépendance git pas encore clonée est signalée sur `project.phrt`, et `thrust fetch` la clone. Dans `project.phrt`, le serveur montre ses erreurs et complète ses blocs et ses réglages ; tant qu'il a une erreur, les fichiers sont vérifiés comme s'il n'y avait pas de projet.

Les options globales, et `-e`, `--target`, `--unsafe-arrays` et `--freestanding` de `compile`, écrites après `--lsp`, s'appliquent aux compilations du serveur : `thrust --lsp -I lib --target linux-x64`.

Le dossier `editors` du dépôt contient ce dont les éditeurs ont besoin.

### Vim

`editors/vim` est un plugin pour les fichiers `.thrt`, et pour les fichiers `.phrt` dont il colore aussi les blocs et les réglages : coloration, indentation des blocs, commentaires `//` et `/* */` pour `gq` et les plugins de commentaires, et `%` entre un mot de bloc, ses `elif`/`else` et son `end` avec matchit. Il n'a pas de client de langage. Dans le `.vimrc` :

```vim
set runtimepath+=/path/to/thrust/editors/vim
packadd! matchit
filetype plugin indent on
syntax on
```

### Neovim

Le plugin Vim marche aussi dans Neovim. Neovim 0.11 lance le serveur avec :

```lua
vim.lsp.config('thrust', { cmd = { 'thrust', '--lsp' }, filetypes = { 'thrust' }, root_markers = { '.git' } })
vim.lsp.enable('thrust')
```

### Helix

Helix n'a pas de grammaire pour thrust, donc pas de coloration. Dans `languages.toml` :

```toml
[language-server.thrust]
command = "thrust"
args = ["--lsp"]

[[language]]
name = "thrust"
scope = "source.thrust"
file-types = ["thrt"]
roots = []
comment-token = "//"
block-comment-tokens = { start = "/*", end = "*/" }
language-servers = ["thrust"]
```

### Visual Studio Code

`editors/vscode` est une extension avec la coloration et le client de langage, pour les fichiers `.thrt` et pour les fichiers `.phrt`, le langage `thrust project`, dont elle colore aussi les blocs et les réglages. Les réglages `thrust.path` et `thrust.arguments` donnent le compilateur et les options après `--lsp`. Pour la construire et l'installer :

```sh
cd editors/vscode
npm install
npm run package
code --install-extension thrust-0.1.0.vsix
```

## Cibles

Les noms ont la forme `<système>-<architecture>`, par exemple `linux-x64`, `linux-aarch64`, `macos-aarch64`, `windows-x64`, `wasm32` ou `elf-riscv32` pour le bare metal. `thrust --target-list` donne la liste complète. `int`, `uint` et les pointeurs ont la taille du mot de la cible : 8 octets sur les cibles 64 bits, 4 octets sur les cibles 32 bits.

Les appels système `call0` … `call6` n'existent que sur les cibles Linux. Sur les autres cibles, un programme parle au système par des fonctions `extern`.

`elf-avr` est légèrement optimisé en `-O0`, car LLVM ne sait pas y construire les appels à travers un pointeur autrement. `mcu-x86` est refusée : c3c ne sait pas construire pour elle, `elf-x86` est la cible la plus proche.

## Bibliothèques

Avec `-static` ou `-shared`, thrust construit une bibliothèque avec l'ABI C et sans point d'entrée. Ses fonctions sont exportées sous leur nom, que `#pragma export` et `#pragma internal` modifient, voir [Préprocesseur](preprocessor). Les fonctions de la bibliothèque standard sont faibles dans une bibliothèque : le programme qui la lie, ou une autre bibliothèque, a les mêmes, et l'éditeur de liens en garde une copie.
