# Contrôle de flux

## Branches

```text
if <condition> go <corps> [elif <condition> go <corps>]* [else <corps>] end
```

La condition est n'importe quel code qui laisse un `bool` au sommet de la pile. Chaque chemin d'une branche doit laisser une pile avec les mêmes types, et une branche sans `else` ne doit pas modifier la pile.

@example branches

## Boucles

```text
during <condition> go <corps> end
```

La condition s'exécute avant chaque tour et le corps s'exécute tant qu'elle vaut `true`. Le corps doit laisser la pile comme il l'a trouvée.

@example loops

La condition peut contenir du code qui n'est pas un test : `during <travail> <test> go end` exécute `<travail>` jusqu'à ce que `<test>` soit faux, comme une boucle do-while.

## Retour anticipé

`ret` quitte la fonction tout de suite. La pile doit alors contenir les résultats de la fonction.

@example early_return
