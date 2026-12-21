# Erreurs de projet

Les erreurs de `project.phrt`, voir [Projets](projects).

## E1101: bloc inconnu

`project.phrt` est fait d'un bloc `project`, de cibles : `executable`, `static_library` et `shared_library`, et de blocs `dependency`, chacun écrit `<bloc> <nom> as … end`.

```thrust
executabel demo as main "main.thrt" end
```

Nommez un bloc qui existe :

```thrust
executable demo as main "main.thrt" end
```

## E1102: mauvais réglage

Chaque bloc prend les réglages `main`, `entry`, `optimize`, `unsafe_arrays`, `freestanding`, `define`, `addin`, `link_arg`, `platform` et `output`, et le bloc `project` aussi `version`. Chaque réglage prend une valeur de sa sorte : une chaîne pour un chemin, un nom pour `entry`, un nom et des mots jusqu'à `end` pour `define`.

```thrust
executable demo as main main.thrt end
```

Écrivez le chemin comme une chaîne :

```thrust
executable demo as main "main.thrt" end
```

## E1103: cible sans fichier racine, ou en double

Chaque cible a un nom à elle et un fichier racine, `main`, d'où part sa compilation ; un projet a au moins une cible.

```thrust
executable demo as end
```

Nommez le fichier racine :

```thrust
executable demo as main "main.thrt" end
```

## E1104: mauvaise dépendance

Une dépendance nomme le dossier d'un autre projet avec `path`, ou son dépôt git avec `git` et au plus un `tag`, une `branch` ou un `commit`, une seule fois, et ce projet a une bibliothèque, `static_library` ou `shared_library` : `addin "<dépendance>/<fichier>"` cherche dans le dossier de son fichier racine. Deux projets ne peuvent pas dépendre l'un de l'autre, et deux dépendances de même nom sont le même projet, et deux dépendances git de même nom viennent d'une url, à une révision. Le projet d'une dépendance a une `version` que son exigence accepte. Le dépôt doit pouvoir être cloné, et avoir la révision. Les projets ne peuvent pas lier deux versions d'une même bibliothèque.

```thrust
dependency shapes as end
executable demo as main "main.thrt" end
```

Donnez le dossier de son projet, comme `path "../shapes"`, ou retirez-la :

```thrust
executable demo as main "main.thrt" end
```

## W1101: dépendance git par ssh

Une dépendance git clonée par ssh, avec une url `ssh://…` ou `utilisateur@hôte:chemin`, demande une clé que l'hôte connaît : un dépôt public laisse rarement entrer ainsi, si bien que le projet ne se construit pas chez ses autres utilisateurs. Elle est clonée quand même.

```thrust
dependency json as git "git@example.invalid:json.git" end
executable demo as main "main.thrt" end
```

Donnez son url https, comme `git "https://example.com/json.git"`, ou retirez-la :

```thrust
executable demo as main "main.thrt" end
```
