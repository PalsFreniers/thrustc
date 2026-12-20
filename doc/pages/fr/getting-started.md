# Démarrage

## Prérequis

- **c3c**, le compilateur C3, version 0.8.6 ou plus récente, dans votre `PATH`. thrust est écrit en C3 et utilise `c3c` pour compiler le LLVM IR qu'il produit : il sert donc à construire thrust et à compiler les programmes thrust.
- **Linux** pour exécuter les exemples tels quels : ils écrivent sur la sortie standard avec des appels système Linux.

## Construire le compilateur

À la racine du projet :

```text
c3c build
```

Le compilateur est `build/thrust`. `c3c test` lance sa suite de tests, qui comprend chaque exemple de cette documentation.

## Un premier programme

Enregistrez ce programme sous le nom `hello.thrt` :

@example hello

Compilez-le et lancez-le :

```text
thrust run hello.thrt
```

`run` compile le fichier et lance le programme une fois construit (`compile` le compile seulement). L'exécutable est écrit à côté de la source, sous le nom `hello`, avec le LLVM IR dans `hello.ll`.

## Organisation d'un programme

- `addin "std/io"` inclut l'entrée et la sortie de la [bibliothèque standard](library), et `use std` permet d'écrire `io::…` pour `std::io::…`.
- `fn main -> int as … end` est le point d'entrée. Il ne prend rien et laisse un `int` sur la pile, le code de sortie du programme.
- `"Hello, thrust!\n"` empile une chaîne, et sa méthode `:print` l'écrit sur la sortie standard.
- `0` est le code de sortie.

La [page suivante](cli) liste les options du compilateur.
