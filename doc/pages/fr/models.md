# Models

Un model liste des méthodes. Une valeur d'un model contient une valeur de n'importe quel type qui les a, et appelle les méthodes de ce type : une fonction qui prend un `Shape` marche avec tout type qui a les méthodes de `Shape`.

@example models

## Déclarer un model

```text
model <nom> [is <model> and …] has
  fn <méthode> <paramètres> -> <résultats> end
  fn <méthode> <paramètres> -> <résultats> as <corps> end
  …
end
```

Chaque méthode s'écrit comme un `extern`, sans son receveur : le receveur est toujours un pointeur vers la valeur, si bien qu'une méthode d'un model peut la changer. Un model peut n'avoir aucune méthode : tout type les a toutes.

`Self` est le type qui satisfait le model, dans les signatures et les corps de ses méthodes : `fn less Self other -> bool end` prend une valeur du même type, par copie, et `ptr Self` son adresse.

Une méthode qui a un corps sert aux types qui n'ont pas de méthode de ce nom : le corps est compilé pour chacun d'eux, comme une instance d'un générique, avec `self` pour receveur, un `ptr Self`. Un type qui a sa propre méthode s'en sert à la place. Un type reçoit le corps quand il dit qu'il est le model, avec `is`, quand un paramètre de type le prend (voir plus bas), ou quand il devient une valeur du model. `:as` ne donne les corps qu'aux types qui disent qu'ils sont le model : un autre type ne le satisfait là qu'avec sa propre méthode pour chaque méthode du model.

Un model peut être d'autres models, nommés après `is` : il a leurs méthodes d'abord, si bien qu'un type qui le satisfait les a toutes, et qu'une valeur du model est une valeur de chacun d'eux. Le même model atteint deux fois n'en fait qu'un ; deux méthodes du même nom venues de deux models sont refusées.

@example traits

## Satisfaire un model

Un type satisfait un model quand il a chacune de ses méthodes (voir [Méthodes](methods)), avec les mêmes paramètres et résultats et un pointeur vers le type comme dernier paramètre : pour le `Shape` ci-dessus, `fn Circle:area ptr Circle self -> float64 as … end`.

Une méthode `private` ne compte que là où on peut l'appeler : dans son namespace. En dehors, `@Shape` et `is Shape` refusent le type ([E0319](errors/names), [E0318](errors/names)) et `:as[Shape]` donne `none` ; une fonction du namespace peut tout de même faire la valeur du model et la donner au-dehors.

Un type n'a pas besoin de le dire, mais il peut, avec `is` après son nom : le compilateur vérifie alors ses méthodes une fois tout le programme lu ([E0318](errors/names)). `and` nomme plusieurs models :

```thrust
struct Circle is Shape and Named float64 radius end
enum uint8 Size is Named SMALL BIG end
type int as Meters is Named
```

`is` s'écrit après le nom dans toute déclaration de type : `struct` et `union`, génériques ou non, dont chaque instance est vérifiée, `enum` et `type`. Hors de la déclaration, au niveau du fichier, `<type> is <model> and … end` le dit pour un type déclaré ailleurs, comme `int is Ordered end`.

## Paramètres de type qui veulent des models

Un paramètre de type d'une fonction, d'une struct ou d'une union générique peut vouloir des models : `fn largest[T is Ordered]`, `struct Set[T is Hash and Equal,V]`. Chaque instance vérifie que ses types les satisfont, une fois le programme lu ([E0321](errors/names)) ; le corps est toujours compilé pour chaque instance, si bien qu'il peut appeler les méthodes des models sur ses valeurs, même celles qui prennent un `Self`. Les models ne le limitent pas non plus : le corps peut appeler d'autres méthodes, que les types de chaque instance doivent alors avoir.

## Valeurs d'un model

Une valeur d'un model contient deux adresses : la table des méthodes du type de sa valeur, et l'adresse de cette valeur, qui n'est pas copiée. C'est une valeur comme les autres : un paramètre, un binding, un membre de struct ou une valeur d'un `va_list`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `@<model>` | `ptr T -> <model>` | La valeur du model pour la valeur à l'adresse ; `T` doit satisfaire le model ([E0319](errors/names)). |
| `@<model>` | `<autre model> -> <model>` | La même valeur, quand le model est l'un des models de l'autre, sans recherche. |
| `:as[<model>]` | `<autre model> -> Option[<model>]` | La même valeur comme valeur du model quand son type le satisfait, sinon `none`. |
| `i args :as[<model>]` | `indice va_list -> Option[<model>]` | La valeur `i` du `va_list`, comme valeur du model quand son type le satisfait, sinon `none` ; seul un type qui dit `is <model>` reçoit ses corps (`addin "std/option"`). |
| `:<méthode>` | `<paramètres> <model> -> <résultats>` | Appelle la méthode du type de la valeur, avec son adresse ; pas une méthode qui prend ou rend un `Self`, dont la valeur ne connaît pas le type ([E0322](errors/names)). |
| `:type` | `<model> -> uint64` | Le `typeid` du type de la valeur. |
| `:type_name` | `<model> -> str` | Son nom, par exemple `Circle`. |

L'adresse doit rester valide tant que la valeur du model sert : celle d'un `alloc`, d'un paramètre `ptr T`, ou d'une valeur d'un `va_list` dans la fonction qui l'a fait. `:as` connaît les types du programme compilé : dans une bibliothèque compilée à part, une valeur d'un type que seul le programme déclare donne `none`. Un model sans méthodes ni models à lui, comme `model Any has end`, est satisfait par tout type : `:as[Any]` donne toujours la valeur, même dans une bibliothèque, sans recherche ; elle ne connaît que `:type` et `:type_name`.
