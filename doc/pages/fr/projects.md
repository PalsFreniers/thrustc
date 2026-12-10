# Projets

Un projet est un dossier avec un fichier `project.thrt`. Il nomme les cibles que le projet construit : chacune est compilée à partir d'un fichier racine, qui atteint les autres avec `addin`.

`thrust new demo` en crée un, dans le nouveau dossier `demo` ; `thrust init` en crée un dans le dossier courant, nommé comme lui. Les deux font un exécutable dont le `main` ne fait encore rien ; `thrust new lib geo` fait plutôt une bibliothèque statique, avec ses noms dans `namespace geo` (`exe` est la valeur par défaut). Ils démarrent aussi un dépôt git avec un `.gitignore` pour `build/`, quand git est installé et que le dossier n'est pas déjà dans un dépôt ; `--no-git` l'empêche.

```text
demo/
  project.thrt
  src/main.thrt
  src/helper.thrt
```

```thrust
project "demo" version "0.1.0"
  include "vendor"
end

executable demo
  main "src/main.thrt"
  optimize 2
end

static_library shapes
  main "src/shapes.thrt"
end
```

`project.thrt` est lu par le lexeur et le préprocesseur du langage : les commentaires et `#if OS "linux" =` y marchent, avec les noms de la machine hôte.

## Blocs

| Bloc | Effet |
| --- | --- |
| `project "<nom>" … end` | Le nom du projet, sa `version`, et les réglages dont part chaque cible. |
| `executable <nom> … end` | Un exécutable. |
| `static_library <nom> … end` | Une bibliothèque statique, comme `-static`. |
| `shared_library <nom> … end` | Une bibliothèque partagée, comme `-shared`. |
| `dependency <nom> path "<dossier>" end` | Un autre projet, voir [Dépendances](projects#dependencies). |

## Réglages

| Réglage | Effet |
| --- | --- |
| `main "<chemin>"` | Le fichier racine, depuis le dossier du projet. Chaque cible en a un. `addin` cherche dans son dossier. |
| `entry <nom>` | La fonction d'entrée, comme `-e`. |
| `optimize <niveau>` | Le niveau du profil release : `0` à `5`, `size`, `tiny` ou `fast`. |
| `unsafe_arrays` | Comme `--unsafe-arrays`. |
| `define <nom>` | Comme `-D<nom>`. |
| `include "<chemin>"` | Un dossier pour `addin`, comme `-I`. |
| `link "<arg>"` | Un argument de l'éditeur de liens, comme `-z`. |
| `platform "<cible>"` | Compile pour une autre cible, comme `--target`. |
| `output "<nom>"` | Le nom de la sortie, le nom de la cible par défaut. |
| `version "<version>"` | La version du projet, dans le bloc `project` seulement. |

Une cible prend les réglages du bloc `project`, puis les siens : les listes (`define`, `include`, `link`) s'ajoutent, les autres les remplacent.

## Dépendances

```thrust
dependency shapes path "../shapes" end
```

rend accessible la bibliothèque d'un autre projet : le projet de `../shapes` a une `static_library` ou une `shared_library`, et `addin "shapes/circle"` lit `circle.thrt` dans le dossier de son fichier racine. `addin "shapes"` seul lit son fichier racine. Les fichiers de `shapes` sont compilés avec le programme, avec les `include` de sa bibliothèque ; les autres réglages sont ceux du projet qui construit.

Chaque projet ne voit que ses propres dépendances : quand `shapes` dépend de `math`, les fichiers de `shapes` atteignent `math`, mais le projet doit aussi déclarer `math` pour l'utiliser.

## Commandes

Les commandes cherchent `project.thrt` dans le dossier courant, puis dans les dossiers au-dessus.

| Commande | Effet |
| --- | --- |
| `thrust build [cible]` | Construit toutes les cibles, dans l'ordre du fichier, ou une seule. |
| `thrust run [cible] [-- <args>]` | Construit l'exécutable et le lance avec les arguments après `--`. Sans nom, le projet ne doit avoir qu'un exécutable. |
| `thrust clean` | Supprime le dossier `build` du projet. |

`-s` les rend silencieuses. Par défaut, les cibles sont construites dans le profil debug, dans `build/debug` : sans optimisation, avec les informations de débogage de `-debug`. `--release` les construit dans `build/release`, au niveau de `optimize`, `-O3` par défaut, sans les informations de débogage. Les options globales, comme `-I` et `-D`, s'appliquent aussi : `thrust -D TRACE build`.

`thrust run <fichier>` compile et lance toujours un fichier seul, voir [Ligne de commande](cli).
