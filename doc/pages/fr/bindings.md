# Bindings

## let et peek

```text
let <type> <nom> … in <corps> end
peek <type> <nom> … in <corps> end
```

`let` prend des valeurs sur la pile et leur donne un nom, et `peek` les nomme sans les retirer. Comme pour les paramètres, le dernier nom prend le sommet de la pile. Un nom empile à nouveau sa valeur à chaque utilisation. Les bindings existent jusqu'au `end`, et un binding peut masquer un paramètre ou un binding extérieur du même nom.

@example let_peek

## Types des bindings

Un type est une contrainte stricte : la valeur doit se convertir implicitement vers lui, puis elle prend ce type. `any` garde le type de la valeur, que `istype` peut tester. Une struct prend une valeur, ou les valeurs de ses membres, et `p.x` empile un membre.

@example bindings_any

## Adresses des bindings

`addrof <nom>` copie le binding dans le cadre de la fonction, une seule fois, et empile l'adresse de la copie en `ptr T`. Le binding est ensuite lu depuis la copie, donc les écritures faites par l'adresse sont visibles. `addrof <nom>.<membre>` donne l'adresse d'un membre. Cela marche pour les paramètres et pour les bindings de tout type, `any` compris.

@example binding_address
