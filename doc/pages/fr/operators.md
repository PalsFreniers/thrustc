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

## Lire et écrire

`,` et `.` peuvent aussi être définis, pour un type de pointeur donné, avec des formes imposées :

```text
operator , ptr T <nom> -> T as … end
operator strict . T <valeur> ptr T <adresse> as … end
```

Ils remplacent les lectures et écritures à travers un `ptr T` : `,` et `.`, les mots `,T` et `.T`, les membres de ce type lus à travers des pointeurs et les copies de paramètres. Dans sa propre définition, un opérateur atteint la mémoire par un autre type de pointeur.

@example accessor_operators
