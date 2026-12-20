# Option et Result

`addin "std/option"` donne deux structs génériques de la bibliothèque standard, sur Linux :

- `std::option::Option[T]`, un `T` qui peut manquer : `5 std::option::some[int]` contient une valeur, `std::option::none[int]` n'en contient pas ;
- `std::result::Result[T,E]`, un `T` ou l'erreur `E` qui l'a empêché : `5 std::result::ok[int,Error]` ou `e std::result::err[int,Error]`.

Deux mots du langage les prennent au sommet de la pile :

- `try` donne la valeur, ou rend tout de suite l'échec : la fonction rend un `none`, ou un `err` avec la même erreur, après son code différé, comme `ret`. La fonction ne rend qu'une `std::option::Option` pour une `Option`, et qu'un `std::result::Result` avec le même type d'erreur `E` pour un `Result` ;
- `unwrap` donne la valeur, ou arrête le programme : il écrit `<fichier>:<ligne>:<colonne>: unwrap on a none` (ou `on an err`) sur la sortie d'erreur et sort avec le code 101, après les fonctions de `#pragma atexit` : ce que le programme a écrit vient d'abord.

@example options

| Mot | Pile | Effet |
| --- | --- | --- |
| `std::option::some[T]` | `T -> Option[T]` | Une valeur. |
| `std::option::none[T]` | `-> Option[T]` | Pas de valeur. |
| `:is_some`, `:is_none` | `Option[T] -> bool` | Si elle contient une valeur. |
| `:or` | `T Option[T] -> T` | La valeur, ou celle du dessous. |
| `std::result::ok[T,E]` | `T -> Result[T,E]` | Une valeur. |
| `std::result::err[T,E]` | `E -> Result[T,E]` | Une erreur. |
| `:is_ok`, `:is_err` | `Result[T,E] -> bool` | S'il contient une valeur. |
| `:or` | `T Result[T,E] -> T` | La valeur, ou celle du dessous. |
| `:error` | `Result[T,E] -> E` | L'erreur ; arrête le programme pour un `ok`. |
| `:ok` | `Result[T,E] -> Option[T]` | La valeur, sans l'erreur. |

Les méthodes sont celles de [Méthodes](methods) : `x :is_some` prend la struct elle-même, lue avec `,` depuis un pointeur.
