# Assembleur

## Dans une fonction

```text
asm <type> <nom>[:<registre>] … [-> <type> [<nom>][:<registre>] …] [uses <registre> …] as "<ligne>" … end
```

Un bloc `asm` dans une fonction exécute des lignes d'assembleur. Il prend ses valeurs sur la pile, comme une fonction, et y laisse ses résultats. Dans le texte, `{nom}` est le registre d'une valeur, et un résultat sans nom s'appelle `ret`. `{{` et `}}` sont des accolades.

@example assembly

- Une valeur est un entier, un `bool` ou un pointeur, dans un registre choisi par le compilateur, ou celui écrit après `:`, comme `int n:rax`.
- L'optimiseur ne supprime ni ne déplace jamais le bloc. Il peut changer la mémoire et les drapeaux ; `uses` liste les autres registres qu'il change, comme `uses rcx r11`. `uses` n'est un mot-clé qu'à cet endroit : ailleurs, c'est un nom comme un autre.
- Sur x86, le texte suit la syntaxe de nasm : Intel sans préfixes, `mov rax, rdi`. Les autres architectures n'ont qu'une syntaxe.
- L'assembleur est vérifié par LLVM, à la construction du programme : une instruction ou un registre faux est signalé à ce moment-là.

## Hors d'une fonction

`asm "<ligne>" … end` hors d'une fonction donne des lignes à l'assembleur du programme, comme une fonction en assembleur, déclarée avec `extern` pour l'appeler. Ses lignes ne prennent pas de valeurs.
