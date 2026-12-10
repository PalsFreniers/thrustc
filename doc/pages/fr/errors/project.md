# Erreurs de projet

Les erreurs de `project.thrt`, voir [Projets](projects).

## E1101: bloc inconnu

`project.thrt` est fait d'un bloc `project` et de cibles : `executable`, `static_library` et `shared_library`.

```thrust
executabel demo main "main.thrt" end
```

Nommez un bloc qui existe :

```thrust
executable demo main "main.thrt" end
```

## E1102: mauvais réglage

Chaque bloc prend les réglages `main`, `entry`, `optimize`, `unsafe_arrays`, `define`, `include`, `link`, `platform` et `output`, et le bloc `project` aussi `version`. Chaque réglage prend une valeur de sa sorte : une chaîne pour un chemin, un nom pour `entry` et `define`.

```thrust
executable demo main main.thrt end
```

Écrivez le chemin comme une chaîne :

```thrust
executable demo main "main.thrt" end
```

## E1103: cible sans fichier racine, ou en double

Chaque cible a un nom à elle et un fichier racine, `main`, d'où part sa compilation ; un projet a au moins une cible.

```thrust
executable demo end
```

Nommez le fichier racine :

```thrust
executable demo main "main.thrt" end
```
