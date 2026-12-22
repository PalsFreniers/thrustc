# Opérateurs

## Définir des opérateurs

```text
operator [strict] <symbole> <type> <nom> <type> <nom> -> <type> as <corps> end
operator <symbole> <type> <nom> -> <type> as <corps> end
```

Un programme peut donner un sens à `+ - * / % << >> & | ^ = != < > <= >= [+] [-]`, et aux unaires `~` et `!`, pour des types où le compilateur n'en a pas : structs, types créés avec `type`, unions, etc. Un opérateur est une fonction que le compilateur appelle quand les types sur la pile sont exactement ceux de ses paramètres.

- Sans `strict`, un opérateur binaire marche aussi avec ses opérandes dans l'autre ordre.
- Avec `strict`, l'ordre est celui des paramètres.
- Les comparaisons doivent renvoyer un `bool`.
- Définir un opérateur deux fois, ou un opérateur qui existe déjà pour ces types, est une erreur.
- Un opérateur du programme ne peut pas servir pendant la compilation.

@example operators

## Opérateurs génériques

```text
operator[T] [strict] <symbole> <type> <nom> … -> <type> as <corps> end
```

Les paramètres de type suivent le mot-clé, comme ceux d'une [fonction générique](generics) : `[T,U]`, `[T is Ordered]`, `[T,uint N]`, mais pas de paquet. Tout opérateur peut être générique, `at`, `,` et `.` aussi. Rien ne donne les types à l'emploi : ils sont trouvés d'après les opérandes sur la pile.

- Au moins un opérande nomme une struct ou une union générique, comme `Box[T]` ou `ptr List[T]`, et chaque paramètre est dans le type d'un opérande.
- Un opérateur écrit pour exactement ces types, comme `Box[bool]`, passe avant les génériques. Deux opérateurs génériques qui prennent les mêmes opérandes sont une erreur là où ils servent.
- Le corps est vérifié pour chaque jeu de types, au premier emploi de l'opérateur.

@example generic_operators

## Lire et écrire

`,` et `.` peuvent aussi être définis, pour un type de pointeur donné, avec des formes imposées :

```text
operator , ptr T <nom> -> T as … end
operator strict . T <valeur> ptr T <adresse> as … end
```

Ils remplacent les lectures et écritures à travers un `ptr T` : `,` et `.`, les mots `,T` et `.T`, les membres de ce type lus à travers des pointeurs et les copies de paramètres. Dans sa propre définition, un opérateur atteint la mémoire par un autre type de pointeur.

@example accessor_operators

## Indexer

```text
operator at <type> <conteneur> <type> <indice> … -> <type> … as <corps> end
```

`at` indexe les tableaux par des entiers. Un programme peut le définir pour ses propres conteneurs, et pour d'autres indices d'un tableau, comme un `str` : `at <conteneur> <indice> … end` appelle alors l'opérateur qui prend les valeurs laissées entre `at` et `end`.

- Le premier paramètre est le conteneur, les autres sont les indices : un ou plusieurs, de n'importe quel type.
- Il renvoie une ou plusieurs valeurs de n'importe quel type. Avec un `ptr T`, `,` et `.` lisent et écrivent l'élément après `end`.
- Le conteneur a exactement le type du paramètre : un opérateur sur `ptr Grid` ne prend pas un `Grid`. Les indices se convertissent comme les arguments d'une fonction, donc `at grid 1 2 end` marche avec des indices `uint`.
- Un opérateur qui a exactement les types de la pile passe en premier. Quand plusieurs autres pourraient convertir les indices, c'est une erreur : convertissez-les.
- L'ordre est toujours celui des paramètres : `strict` est accepté et ne change rien.
- L'opérateur vérifie lui-même ses bornes. `items`, `range`, `view` et `.*` restent réservés aux tableaux.

@example operator_at
