# Projets

Un projet est un dossier avec un fichier `project.phrt`. Il nomme les cibles que le projet construit : chacune est compilée à partir d'un fichier racine, qui atteint les autres avec `addin`.

`thrust new demo` en crée un, dans le nouveau dossier `demo` ; `thrust init` en crée un dans le dossier courant, nommé comme lui. Les deux font un exécutable dont le `main` affiche `Hello, world!` ; `thrust new lib geo` fait plutôt une bibliothèque statique, avec ses noms dans `namespace geo` et un premier test dans `tests/geo.thrt` (`exe` est la valeur par défaut). Ils démarrent aussi un dépôt git avec un `.gitignore` pour `build/`, quand git est installé et que le dossier n'est pas déjà dans un dépôt ; `--no-git` l'empêche.

```text
demo/
  project.phrt
  src/main.thrt
  src/helper.thrt
```

```thrust
project "demo" as version "0.1.0"
  addin "vendor"
end

executable demo as
  main "src/main.thrt"
  optimize 2
  define LEVEL 2 end
end

static_library shapes as
  main "src/shapes.thrt"
end
```

`project.phrt` est écrit dans la syntaxe du langage et lu par son lexeur et son préprocesseur : chaque bloc est `<bloc> <nom> as … end`, comme une fonction, les commentaires et `#if OS "linux" =` y marchent, avec les noms de la machine hôte.

## Blocs

| Bloc | Effet |
| --- | --- |
| `project "<nom>" … end` | Le nom du projet, sa `version`, et les réglages dont part chaque cible. |
| `executable <nom> … end` | Un exécutable. |
| `static_library <nom> … end` | Une bibliothèque statique, comme `-static`. |
| `shared_library <nom> … end` | Une bibliothèque partagée, comme `-shared`. |
| `dependency <nom> path "<dossier>" end` ou `dependency <nom> git "<url>" … end` | Un autre projet, voir [Dépendances](projects#dependencies). |

## Réglages

| Réglage | Effet |
| --- | --- |
| `main "<chemin>"` | Le fichier racine, depuis le dossier du projet. Chaque cible en a un. `addin` cherche dans son dossier. |
| `entry <nom>` | La fonction d'entrée, comme `-e`. |
| `optimize <niveau>` | Le niveau du profil release : `0` à `5`, `size`, `tiny` ou `fast`. |
| `unsafe_arrays` | Comme `--unsafe-arrays`. |
| `freestanding` | Comme `--freestanding`. |
| `define <nom> <mots> end` | Une macro, comme `define` dans le langage : les fichiers de la cible l'ont, comme si elle venait avant le fichier racine. Sans mots, seul `#ifdef` la voit. |
| `addin "<chemin>"` | Un dossier où cherchent les `addin` des fichiers, comme `-I`. |
| `link_arg "<arg>"` | Un argument de l'éditeur de liens, comme `-z` et `#pragma link_arg`. |
| `platform "<cible>"` | Compile pour une autre cible, comme `--target`. |
| `output "<nom>"` | Le nom de la sortie, le nom de la cible par défaut. |
| `version "<version>"` | La version du projet, dans le bloc `project` seulement. |

Une cible prend les réglages du bloc `project`, puis les siens : les listes (`define`, `addin`, `link_arg`) s'ajoutent, les autres les remplacent.

## Dépendances

```thrust
dependency shapes as path "../shapes" end
```

rend accessible la bibliothèque d'un autre projet : le projet de `../shapes` a une `static_library` ou une `shared_library`, et `addin "shapes/circle"` lit `circle.thrt` dans le dossier de son fichier racine. `addin "shapes"` seul lit son fichier racine. Les fichiers de `shapes` sont compilés avec le programme, avec les dossiers `addin` de sa bibliothèque, et les `link_arg` de sa bibliothèque vont à l'éditeur de liens, une fois chacun ; les autres réglages sont ceux du projet qui construit. Deux versions d'une même bibliothèque ne peuvent pas être liées : `-l:libssl.so.1.1` et `-l:libssl.so.3`, ou `-lfoo` avec d'autres `-L`.

Une dépendance peut exiger des versions de son projet, `dependency shapes as path "../shapes" version "^1.2" end`, lues comme le fait cargo : `1.2` ou `^1.2` prend les versions compatibles, de 1.2.0 à avant 2.0.0 (de 0.2.0 à avant 0.3.0 pour `^0.2`), `~1.2` les versions 1.2.*, `=1.2.3` celle-là seule, et `>=1.2` toute version suivante. Le build s'arrête quand la `version` du projet de la dépendance n'en fait pas partie, ou qu'il n'en a pas.

Chaque projet ne voit que ses propres dépendances : quand `shapes` dépend de `math`, les fichiers de `shapes` atteignent `math`, mais le projet doit aussi déclarer `math` pour l'utiliser.

### Dépendances git

```thrust
dependency json as git "https://example.com/json.git" tag "v1.0" end
```

prend le projet dans un dépôt git, à un `tag`, une `branch` ou un `commit` ; sans eux, à sa branche par défaut. Le premier build le clone dans `build/deps/json`, avec la commande `git`, et écrit son commit dans `lock.phrt`, à côté de `project.phrt` : gardez ce fichier avec le projet. Les builds suivants prennent ce commit, sans le réseau, même quand la branche a avancé. `thrust update` reprend les commits des tags et des branches, et `thrust update json` seulement celui de `json`. `thrust fetch` les clone sans construire, pour l'éditeur, qui n'utilise pas le réseau.

Donnez l'url https d'un dépôt : git clone aussi par ssh, `ssh://…` ou `git@hôte:chemin`, avec une clé que l'hôte connaît, mais un dépôt public laisse rarement entrer ainsi, si bien que le projet avertit ([W1101](errors/project)).

Quand `project.phrt` change l'url ou la révision d'une dépendance, le build suivant la reprend, elle seule. Les dépendances git des dépendances sont aussi clonées dans le `build/deps` du projet, avec leurs commits dans son `lock.phrt` : deux d'entre elles de même nom doivent venir de la même url, à la même révision. Deux dépendances de même nom, dans le projet et dans ses dépendances, doivent être le même projet. `thrust clean` supprime les clones avec le reste de `build` : le build suivant les clone à nouveau aux commits de `lock.phrt`.

## Commandes

Les commandes cherchent `project.phrt` dans le dossier courant, puis dans les dossiers au-dessus.

| Commande | Effet |
| --- | --- |
| `thrust build [cible]` | Construit toutes les cibles, dans l'ordre du fichier, ou une seule. |
| `thrust run [cible] [-- <args>]` | Construit l'exécutable et le lance avec les arguments après `--`. Sans nom, le projet ne doit avoir qu'un exécutable. |
| `thrust clean` | Supprime le dossier `build` du projet. |
| `thrust fetch` | Clone les dépendances git aux commits de `lock.phrt`, sans construire. |
| `thrust test [filtre]` | Construit les fichiers de `tests/` et lance leurs tests, voir [Tests](tests). |
| `thrust update [dépendance]` | Reprend les dépendances git, ou l'une d'elles, et écrit leurs commits dans `lock.phrt`. |

`-s` les rend silencieuses. Par défaut, les cibles sont construites dans le profil debug, dans `build/debug` : sans optimisation, avec les informations de débogage de `-debug`. `--release` les construit dans `build/release`, au niveau de `optimize`, `-O3` par défaut, sans les informations de débogage. Les options globales, comme `-I` et `-D`, s'appliquent aussi : `thrust -D TRACE build`.

`thrust run <fichier>` compile et lance toujours un fichier seul, voir [Ligne de commande](cli).
