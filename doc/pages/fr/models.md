# Models

Un model liste des méthodes. Une valeur d'un model contient une valeur de n'importe quel type qui les a, et appelle les méthodes de ce type : une fonction qui prend un `Shape` marche avec tout type qui a les méthodes de `Shape`.

@example models

La syntaxe des models est une première version, qui changera.

## Déclarer un model

```text
model <nom> has
  fn <méthode> <paramètres> -> <résultats> end
  …
end
```

Chaque méthode s'écrit comme un `extern`, sans son receveur : le receveur est toujours un pointeur vers la valeur, si bien qu'une méthode d'un model peut la changer. Un model peut n'avoir aucune méthode : tout type les a toutes.

## Satisfaire un model

Un type satisfait un model quand il a chacune de ses méthodes (voir [Méthodes](methods)), avec les mêmes paramètres et résultats et un pointeur vers le type comme dernier paramètre : pour le `Shape` ci-dessus, `fn Circle:area ptr Circle self -> float64 as … end`.

Un type n'a pas besoin de le dire, mais il peut, avec `is` après son nom : le compilateur vérifie alors ses méthodes une fois tout le programme lu ([E0318](errors/names)). `and` nomme plusieurs models :

```thrust
struct Circle is Shape and Named float64 radius end
enum uint8 Size is Named SMALL BIG end
type int as Meters is Named
```

`is` s'écrit après le nom dans toute déclaration de type : `struct` et `union`, génériques ou non, dont chaque instance est vérifiée, `enum` et `type`.

## Valeurs d'un model

Une valeur d'un model fait deux cellules : la table des méthodes du type de sa valeur, et l'adresse de cette valeur, qui n'est pas copiée. C'est une valeur comme les autres : un paramètre, un binding, un membre de struct ou une valeur d'un `va_list`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `@<model>` | `ptr T -> <model>` | La valeur du model pour la valeur à l'adresse ; `T` doit satisfaire le model ([E0319](errors/names)). |
| `i args :as[<model>]` | `indice va_list -> Option[<model>]` | La valeur `i` du `va_list`, comme valeur du model quand son type le satisfait, sinon `none` (`addin "std/option"`). |
| `:<méthode>` | `<paramètres> <model> -> <résultats>` | Appelle la méthode du type de la valeur, avec son adresse. |
| `:type` | `<model> -> uint64` | Le `typeid` du type de la valeur. |
| `:type_name` | `<model> -> str` | Son nom, par exemple `Circle`. |

L'adresse doit rester valide tant que la valeur du model sert : celle d'un `alloc`, d'un paramètre `ptr T`, ou d'une valeur d'un `va_list` dans la fonction qui l'a fait. `:as` connaît les types du programme compilé : dans une bibliothèque compilée à part, une valeur d'un type que seul le programme déclare donne `none`.
