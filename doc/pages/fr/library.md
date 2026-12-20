# Bibliothèque standard

La bibliothèque standard vient avec le compilateur, dans `lib`, et marche sous Linux pour l'instant. `addin` la trouve sans `-I`, voir [Ligne de commande](cli). Ses noms sont dans l'espace de noms `std` : après `use std`, `std::mem::new[Point]` s'écrit `mem::new[Point]`, voir [Espaces de noms](namespaces).

Un module s'inclut en entier, comme `addin "std/mem"`, ou un fichier à la fois, comme `addin "std/mem/arena"` ; `addin "std"` les inclut tous.

| Module | Contenu |
| --- | --- |
| [crt](library/crt) | Le démarrage du programme, `#v` et `#e` ; chaque exécutable l'a. |
| [io](library/io) | `:print` et ses variantes, le tampon de la sortie standard, les lignes de l'entrée standard. |
| [fmt](library/fmt) | Les entiers, les flottants et les chaînes écrits avec une largeur, une base ou une précision. |
| [fs](library/fs) | Les fichiers et les dossiers : ouverts, lus en entier, écrits, copiés, renommés, supprimés ; les parties d'un chemin. |
| [str](library/str) | Chercher, couper et comparer des chaînes, les nombres qu'elles contiennent, leurs caractères UTF-8, des chaînes qui grandissent. |
| [list](library/list) | `List[T]`, des éléments qui grandissent : ajoutés, retirés, cherchés, triés. |
| [map](library/map) | `Map[K,V]`, des valeurs trouvées par leurs clés. |
| [set](library/set) | `Set[T]`, des éléments présents une seule fois : union, intersection, différence. |
| [hash](library/hash) | Les hachages des clés, et la méthode `:hash` d'un type du programme. |
| [time](library/time) | Les durées, les horloges du système, les dates en UTC et leur texte. |
| [os](library/os) | La sortie du programme, le dossier courant, les octets aléatoires, l'environnement, les options de la ligne de commande, lancer des programmes. |
| [math](library/math) | Les calculs d'entiers vérifiés, les bits, les flottants, les sinus et les logarithmes, le hasard avec une graine. |
| [sys](library/sys) | Les appels du système, bruts ou avec leurs erreurs, et les erreurs du système. |
| [mem](library/mem) | La mémoire dynamique : le tas et les arènes. |
| [check](library/check) | Les vérifications d'un programme qui tourne : une condition, deux valeurs, une option ou un résultat ; un échec l'arrête avec sa place. |
| [option](options) | `Option` et `Result`, pour `try` et `unwrap`. |

`thrust test` ajoute `std/testing` aux fichiers de `tests/`, voir [Tests](tests).
