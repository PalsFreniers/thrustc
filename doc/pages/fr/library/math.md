# math

`addin "std/math"` donne des calculs. Ses mots sont dans `std::math`.

@example math_integers

## Entiers

Ces fonctions marchent sur tous les types entiers, écrits entre crochets : `12 18 math::gcd[int]`. Un résultat qui ne tient pas dans le type, ou qui n'existe pas, donne `none`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `math::checked_add[T]`, `checked_sub[T]`, `checked_mul[T]` | `T a T b -> Option[T]` | La somme, la différence et le produit. Les opérateurs `+`, `-` et `*`, eux, bouclent. |
| `math::abs[T]` | `T a -> Option[T]` | La valeur absolue : `none` pour la plus petite valeur d'un type signé. |
| `math::sign[T]` | `T a -> int` | -1, 0 ou 1. |
| `math::gcd[T]` | `T a T b -> Option[T]` | Le plus grand diviseur commun, jamais négatif ; 0 pour 0 et 0. |
| `math::lcm[T]` | `T a T b -> Option[T]` | Le plus petit multiple commun, jamais négatif ; 0 quand une valeur est 0. |
| `math::pow[T]` | `T base uint exponent -> Option[T]` | La puissance, 1 pour l'exposant 0. |
| `math::isqrt[T]` | `T a -> Option[T]` | La racine carrée arrondie vers le bas, `none` pour une valeur négative. |
| `math::min_of[T]`, `math::max_of[T]` | `-> T` | La plus petite et la plus grande valeur du type. |
| `math::clamp[T]` | `T value T low T high -> T` | `value`, ou la borne la plus proche quand elle est en dehors. Marche aussi sur les flottants, où NaN reste NaN. Un `low` après `high` arrête le programme. |

## Bits

| Mot | Pile | Effet |
| --- | --- | --- |
| `math::count_ones[T]` | `T a -> int` | Le nombre de bits à 1. |
| `math::leading_zeros[T]` | `T a -> int` | Le nombre de 0 avant le premier 1, depuis le bit le plus haut. Pour 0, le nombre de bits du type. |
| `math::trailing_zeros[T]` | `T a -> int` | Pareil, depuis le bit le plus bas. |
| `math::rotate_left[T]`, `math::rotate_right[T]` | `T a int count -> T` | Déplace les bits de `count` places ; ceux qui sortent reviennent de l'autre côté. Un `count` négatif va dans l'autre sens. |
| `math::swap_bytes[T]` | `T a -> T` | Les octets dans l'autre ordre. |
| `math::next_power_of_two[T]` | `T a -> Option[T]` | La plus petite puissance de deux qui vaut au moins `a`. |

## Flottants

@example math_floats

Ces fonctions marchent sur `float64` ; un `float32` se convertit tout seul, et `@float32` reconvertit le résultat. Un résultat qui n'existe pas donne NaN, et rien ne s'arrête : `-1.0 math::sqrt` vaut NaN. Les mêmes valeurs donnent les mêmes bits sur les cinq cibles Linux.

| Mot | Pile | Effet |
| --- | --- | --- |
| `math::PI`, `math::E` | `-> float64` | Les constantes. |
| `math::sqrt` | `float64 x -> float64` | La racine carrée, le flottant le plus proche de la valeur exacte. |
| `math::fabs` | `float64 x -> float64` | La valeur absolue. `math::abs[T]` est pour les entiers. |
| `math::trunc`, `math::floor`, `math::ceil` | `float64 x -> float64` | Le nombre entier voisin de `x` : vers zéro, en dessous, au-dessus. |
| `math::round`, `math::round_even` | `float64 x -> float64` | Le nombre entier le plus proche. Entre deux, `round` s'éloigne de zéro et `round_even` prend le pair : 2.5 donne 3 et 2. |
| `math::fmod` | `float64 x float64 y -> float64` | Le reste de `x` par `y`, exact, avec le signe de `x`. |
| `math::copy_sign` | `float64 x float64 from -> float64` | `x` avec le signe de `from`, aussi celui d'un zéro. |
| `math::is_nan`, `math::is_inf` | `float64 x -> bool` | Si `x` est NaN, ou l'un des deux infinis. |
| `math::lerp` | `float64 a float64 b float64 t -> float64` | La valeur sur le chemin de `a`, pour `t` 0, à `b`, pour `t` 1. |
| `math::to_radians`, `math::to_degrees` | `float64 x -> float64` | Convertit un angle. |

## Nombres aléatoires

@example math_random

`math::random` fait un `math::Random` à partir d'une graine : la même graine donne les mêmes nombres, sur toutes les cibles. Ces nombres peuvent être devinés : pour des clés et des mots de passe, utiliser `os::random` de [os](library/os), qui peut aussi donner une graine.

| Mot | Pile | Effet |
| --- | --- | --- |
| `math::random` | `uint64 seed -> math::Random` | Un générateur, xoshiro256**. |
| `:between` | `int64 low int64 high ptr math::Random -> int64` | Un nombre de `low` à `high`, compris tous les deux. Un `low` après `high` arrête le programme. |
| `:below` | `uint count ptr math::Random -> uint` | Un nombre de 0 à `count`, `count` exclu : un indice. 0 arrête le programme. |
| `:float` | `ptr math::Random -> float64` | Un flottant de 0 à 1, 1 exclu. |
| `:bits` | `ptr math::Random -> uint64` | 64 bits aléatoires. |
| `math::shuffle[T]` | `array T values ptr math::Random source ->` | Met les éléments dans un ordre aléatoire. |

Chaque résultat de `:between` et de `:below` est aussi probable que les autres.
