# Méthodes

## Déclaration

```text
fn <type>:<nom> <paramètres> <receveur> -> <résultats> as <corps> end
```

déclare une méthode d'un type : une fonction nommée `Point:norm` dont le **dernier paramètre**, le receveur, est un `Point` ou un `ptr Point`. Un receveur `Point` est une copie de la valeur ; un receveur `ptr Point` modifie la valeur en place. Tout type a des méthodes : structs, unions, enums, `type` et les types intégrés, comme `fn int:twice int self -> int`.

## Appel

`:norm` appelle la méthode `norm` de la valeur au sommet de la pile : le receveur est au sommet, ses arguments en dessous, comme l'adresse de `.`. La méthode est choisie d'après le type du receveur pendant la vérification du programme :

@example methods

Le receveur doit être ce que la méthode prend : une méthode sur `ptr Point` veut un pointeur, comme le nom d'un `alloc` ou un paramètre `ptr Point`, et une méthode sur `Point` veut la valeur, lue avec `,`. `Point:norm` appelle la méthode directement, comme une fonction ; `addrof Point:norm` empile son adresse.

Dans un espace de noms, une méthode est nommée d'après son type, `geo::Point:norm`, et `private` la garde dans l'espace comme les autres déclarations.

## Méthodes des types génériques

```text
fn <type>[<paramètre>,…]:<nom> <paramètres> <receveur> -> <résultats> as <corps> end
```

déclare une méthode de toutes les instances d'une struct ou d'une union générique. Les paramètres de type sont ceux du type, dans l'ordre, sous les noms que la méthode leur donne. La méthode est créée pour une instance la première fois qu'elle est appelée dessus : `:push` sur un `ptr List[int]` crée `List[int]:push`, avec ses vérifications, voir [Génériques](generics). `List[int]:push` l'appelle directement.

Les fonctions qui prennent un [model](models) prennent tout type qui a ses méthodes.
