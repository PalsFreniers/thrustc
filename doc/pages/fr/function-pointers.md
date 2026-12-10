# Pointeurs de fonction

## Types

```text
fn <types> [-> <types>] end
```

est le type d'un pointeur de fonction, par exemple `fn int int -> int end` ou `fn end`. C'est une seule cellule, de la taille d'un pointeur. Deux types de fonction avec les mêmes cellules sont le même type, sauf si l'un est créé avec `type`.

## Prendre et appeler

`addrof <fonction>` empile l'adresse d'une fonction, fonctions externes comprises. `funcall` appelle la fonction dont l'adresse est au sommet de la pile, avec les arguments situés en dessous, et empile ses résultats.

@example function_pointers

Les pointeurs de fonction de même type se comparent. Ils n'ont pas d'arithmétique, et `@ptr` ou un cast vers un alias les convertit depuis et vers `ptr`.
