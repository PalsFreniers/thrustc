# Ligne de commande

```text
thrust [OPTIONS] -c [OPTIONS DE COMPILATION] <fichier> [ARGUMENTS DU PROGRAMME]
thrust --target-list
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

## Cibles

Les noms ont la forme `<système>-<architecture>`, par exemple `linux-x64`, `linux-aarch64`, `macos-aarch64`, `windows-x64`, `wasm32` ou `elf-riscv32` pour le bare metal. `thrust --target-list` donne la liste complète. `int`, `uint` et les pointeurs ont la taille du mot de la cible : 8 octets sur les cibles 64 bits, 4 octets sur les cibles 32 bits.

Les appels système `call0` … `call6` n'existent que sur les cibles Linux. Sur les autres cibles, un programme parle au système par des fonctions `extern`.

## Bibliothèques

Avec `-static` ou `-shared`, thrust construit une bibliothèque avec l'ABI C et sans point d'entrée. Ses fonctions sont exportées sous leur nom, que `#pragma export` et `#pragma internal` modifient, voir [Préprocesseur](preprocessor).
