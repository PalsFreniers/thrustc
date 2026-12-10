# Enums

## Enums

```text
enum <type entier> <nom> <énumérateur> [const <valeur> end] … end
```

Un enum est un type entier distinct, ses énumérateurs sont ses valeurs, notées `Nom::ÉNUMÉRATEUR`. Le type peut être n'importe quel type entier, et `any` signifie `uint`. Les énumérateurs comptent à partir de 0. Un énumérateur avec une valeur explicite fait repartir le compte après lui, et une valeur automatique déjà prise est sautée, en faisant le tour de la plage du type. Une valeur explicite hors de la plage est une erreur.

Deux valeurs du même enum se comparent. L'arithmétique demande un cast vers le type entier. `sizeof` est la taille du type entier.

@example enums

Un `alias` d'un enum a les mêmes énumérateurs. Un `type` d'un enum est un autre enum : ses énumérateurs ont le nouveau type et ne se comparent pas à ceux de l'original.

## Flags

```text
enum flag <type entier> <nom> … end
```

Les énumérateurs d'un enum de flags sont des puissances de deux : 1, 2, 4 et ainsi de suite, après la valeur précédente. Une valeur explicite doit être une puissance de deux, les combinaisons vont dans des constantes. Un type signé est utilisé comme le type non signé de même largeur, avec un avertissement. Sur les flags, `+` ajoute un flag, `-` en retire un, et `& | ^ ~` les combinent.

@example flags

Les énumérateurs sont des constantes : ils marchent dans `const`, `static_assert`, `#if` et `#ifdef`.
