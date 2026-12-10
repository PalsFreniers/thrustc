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

## Code différé

```text
defer <code> end
```

garde `<code>` jusqu'à la sortie de son bloc : au `end` du bloc, avant le `else` ou le `elif` qui ferme une branche, et à chaque `ret` dans le bloc. Les codes différés d'un bloc s'exécutent dans l'ordre inverse de leur écriture, le dernier d'abord, et ceux des blocs intérieurs avant ceux des blocs extérieurs. Un `defer` dans une boucle s'exécute à la fin de chaque tour. Il libère ce que son bloc a pris, juste à l'endroit où il l'a pris :

@example defer

Le code différé part d'une pile vide et doit la laisser vide : il utilise les bindings, les paramètres et les globales, et ne touche pas aux résultats d'un `ret`. Il ne peut pas contenir de `ret`, et s'écrit dans le corps d'un bloc, pas dans sa condition. Un `defer` est recopié à chaque sortie de son bloc, donc un bloc quitté par plusieurs `ret` en contient plusieurs copies.
