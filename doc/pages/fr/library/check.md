# check

`addin "std/check"` vérifie un programme qui tourne. Ses mots sont dans `std::check` ; chacun prend un message en dernier.

@example check

Quand une vérification échoue, le programme écrit ce qui reste de sa sortie standard, puis la place de la vérification, son message et les valeurs comparées sur la sortie d'erreur, et s'arrête avec le code 102, après les fonctions de `#pragma atexit` :

```text
src/main.thrt:12:9: check failed: the total
  left: 5
  right: 6
```

La place est celle où la vérification est écrite, aussi dans un générique ou une macro : le compilateur la donne avec `#pragma caller_place`, voir [les pragmas](preprocessor). Les vérifications sont les mêmes en debug et en release. Dans un test, `assert` arrête de la même façon.

| Mot | Pile | Échoue quand |
| --- | --- | --- |
| `check::that` | `bool condition str message ->` | `condition` est faux. |
| `check::fail` | `str message ->` | Toujours : pour un cas qui ne peut pas arriver. Il ne revient pas, donc la branche où il est accepte toute pile. |
| `check::equal[T]`, `check::not_equal[T]` | `T left T right str message ->` | `left = right` est faux, ou vrai. |
| `check::less[T]`, `check::less_equal[T]` | `T left T right str message ->` | `left < right`, ou `left <= right`, est faux. |
| `check::greater[T]`, `check::greater_equal[T]` | `T left T right str message ->` | `left > right`, ou `left >= right`, est faux. |
| `check::near` | `float64 left float64 right float64 tolerance str message ->` | `left` et `right` sont plus loin que `tolerance` l'un de l'autre, ou l'un est NaN. |
| `check::some[T]` | `Option[T] value str message -> T` | `value` est `none` ; sinon il donne la valeur. |
| `check::ok[T,E]` | `Result[T,E] value str message -> T` | `value` est un `err`, qu'il écrit ; sinon il donne la valeur. |

Les comparaisons ont besoin de l'opérateur sur `T`, et de `:eprint` pour écrire les valeurs : les entiers, les flottants, `str` et les structs qui les définissent. Un `bool` se vérifie avec `check::that` : `a b ^ ! "same" check::that`. `check::ok` a aussi besoin de `:eprint` sur `E`, que `sys::Error` a.
