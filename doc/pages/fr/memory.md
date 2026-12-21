# Mémoire

## alloc

```text
alloc <type> <nom> [<nombre>] end
alloc any <nom> <octets> end
```

`alloc` réserve de la mémoire : globale au niveau du fichier, dans le cadre de la fonction à l'intérieur d'une fonction. La mémoire n'est pas initialisée. Le nombre est une expression compile-time d'au moins 1 :

- avec un élément (ou sans nombre), le nom empile un `ptr T` ;
- avec plus d'éléments, le nom empile une vue `array T` sur eux, voir [Structs, unions et tableaux](aggregates) ;
- `alloc any` réserve des octets et le nom empile un `ptr`.

## Lire et écrire

`,` lit la valeur pointée par un `ptr T` et `.` écrit la valeur située sous l'adresse. Une struct est lue et écrite cellule par cellule. `+` et `-` déplacent un `ptr T` d'éléments en éléments, et `ptr T ptr T -` compte les éléments entre deux pointeurs. Un `ptr` se déplace en octets, et `,8` … `.64` le lisent et l'écrivent.

@example pointers

## Membres

Sur un binding ou un paramètre de type `ptr S`, et sur le nom d'un `alloc` de struct :

- `p.x` empile la valeur du membre `x` ;
- `addrof p.x` empile son adresse, pour l'écrire avec `.` ;
- `p.next.x` suit les membres de type `ptr S` comme `->` en C.

## Les mots `,T` et `.T`

`,T` lit un `T` à l'adresse du sommet de pile, et `.T` en écrit un. `,T.membre` et `.T.membre` ne lisent ou n'écrivent que ce membre, à travers des structs imbriquées et les éléments de tableaux si besoin, `,Grid.cells.items.2` ; `T` est une struct ou une union. L'adresse doit être un `ptr T` ou un `ptr`. Ces mots sont des raccourcis de `,` et `.` sur un `ptr` du type lu ou écrit, donc ils utilisent les [opérateurs](operators) que le programme définit. Un mot du même nom défini par le programme a la priorité.

@example accessors

## Paramètres

Un paramètre empile sa valeur. `addrof` sur un paramètre le copie dans le cadre, et le paramètre est ensuite lu depuis la copie. Quand le type d'un paramètre a un opérateur `.` défini par le programme, la copie est toujours faite par lui.
