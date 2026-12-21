# fmt

`addin "std/fmt"` écrit des valeurs en texte, avec une largeur, une base ou une précision, dans un tampon : un `array uint8`, comme un `alloc uint8 text 64 end`. Chaque fonction donne la `str` qu'elle a écrite, coupée à la fin du tampon quand le texte ne tient pas, comme le fait `snprintf`.

@example formatting

Les options sont un `std::fmt::Spec`. `fmt::spec` donne celui par défaut, et les mots ci-dessous prennent un `Spec` en premier et le donnent modifié, donc ils se suivent : `fmt::spec 16 fmt::base 8 fmt::width`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `fmt::spec` | `-> Spec` | Base 10, sans largeur, rempli d'espaces, aligné à droite, 6 décimales. |
| `fmt::base` | `Spec uint -> Spec` | La base des entiers, de 2 à 16 ; une autre arrête le programme. |
| `fmt::width` | `Spec uint -> Spec` | Le plus petit nombre d'octets, atteint avec le remplissage. |
| `fmt::fill` | `Spec uint8 -> Spec` | L'octet du remplissage, un espace par défaut. |
| `fmt::left`, `fmt::right`, `fmt::center` | `Spec -> Spec` | Où va le texte dans la largeur ; centré, un remplissage impair met l'octet en trop après lui. |
| `fmt::plus` | `Spec -> Spec` | `+` devant les nombres qui ne sont pas négatifs. |
| `fmt::prefix` | `Spec -> Spec` | `0b`, `0o` ou `0x` dans les bases 2, 8 et 16 ; les autres bases n'en ont pas. |
| `fmt::zeros` | `Spec -> Spec` | Des zéros après le signe et le préfixe jusqu'à la largeur, `-0042`, là où `'0' fmt::fill` écrit `00-42`. |
| `fmt::upper` | `Spec -> Spec` | Les chiffres `A` à `F`, et `INF` et `NAN`. |
| `fmt::precision` | `Spec uint -> Spec` | Les décimales d'un flottant, ou le plus d'octets que `fmt::str` écrit. |

| Mot | Pile | Écrit |
| --- | --- | --- |
| `fmt::int` | `int64 Spec array uint8 -> str` | Un entier signé. |
| `fmt::uint` | `uint64 Spec array uint8 -> str` | Un entier non signé. |
| `fmt::float` | `float64 Spec array uint8 -> str` | Un flottant avec ses décimales, 6 par défaut. |
| `fmt::shortest` | `float64 Spec array uint8 -> str` | Les décimales les plus courtes qui se relisent en ce flottant. |
| `fmt::scientific` | `float64 Spec array uint8 -> str` | Le flottant en puissance de dix : ses décimales les plus courtes, ou autant que la précision. |
| `fmt::shortest32`, `fmt::scientific32` | `float32 Spec array uint8 -> str` | La même chose pour un `float32`. |
| `fmt::str` | `str Spec array uint8 -> str` | Les octets de la chaîne, au plus la précision. |
| `fmt::bool` | `bool Spec array uint8 -> str` | `true` ou `false`. |
| `fmt::ptr` | `ptr Spec array uint8 -> str` | L'adresse en hexadécimal après `0x`, quelle que soit la base ; `null` donne `(null)`. |

Les autres entiers deviennent un `int64` ou un `uint64` avec un cast : `@int64`, `@uint64`.

Un flottant s'écrit comme `printf` l'écrit avec `%f` : les chiffres de sa valeur exacte, le dernier arrondi au plus proche, une égalité vers le chiffre pair, donc `2.5` sans décimale donne `2` et `0.1` avec 20 décimales `0.10000000000000000555`. `-0.0` garde son signe, les infinis sont `inf` et `-inf`, et NaN est `nan`, ou `-nan` quand son bit de signe est mis. La largeur s'applique à eux, `fmt::zeros` non.

`fmt::shortest` écrit le moins de décimales qui se relisent en le même flottant, les plus proches de sa valeur quand il y en a plusieurs, comme Python les écrit : `0.1`, `2.5`, `1.0`, `100.0`, puis en puissance de dix sous `0.0001` et à partir de `1e+16` : `1e-05`, `1.5e+300`, `5e-324`. Un `float32` a les siennes : `0.1 @float32 fmt::spec text fmt::shortest32` écrit `0.1`, là où son `float64` est `0.10000000149011612`. `fmt::scientific` écrit toujours une puissance de dix, d'au moins deux chiffres : `2.5e+00`, `1e-07`. Avec `fmt::precision`, il écrit autant de décimales après le premier chiffre, depuis la valeur exacte comme `%e` en C : `2.500e+00`, et `0.1` avec 20 décimales `1.00000000000000005551e-01`. Ryu, d'Ulf Adams, les trouve ; `fmt::upper` écrit `E`, `INF` et `NAN`.
