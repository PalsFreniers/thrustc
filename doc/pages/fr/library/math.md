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
