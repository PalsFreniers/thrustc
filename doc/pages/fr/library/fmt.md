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

## format

`fmt::format` (`str text va_list args array uint8 buffer -> str`) écrit `text` dans `buffer`, chaque trou `{}` rempli par une valeur de `args` (voir [Fonctions variadiques](variadics)) : le texte écrit, coupé à la fin du tampon comme le fait `snprintf`. `io::printf` l'écrit sur la sortie standard, quelle que soit sa longueur, avec `addin "std/io/printf"` (voir [io](library/io)).

@example format_holes

Un trou sans numéro prend la valeur suivante, `{1}` prend la valeur 1, et les deux se mélangent : `"{} {0} {}"` écrit les valeurs 0, 0 et 1. Les valeurs qu'aucun trou ne prend sont laissées. `{{` et `}}` écrivent une accolade. Après `:`, les réglages sont `[[remplissage]alignement][+][#][0][largeur][.précision][lettre]` :

| Réglage | Effet |
| --- | --- |
| `<`, `>`, `^` | À gauche, à droite, au centre de la largeur ; un octet de remplissage devant, comme `*^`, prend la place des espaces. Les `str`, `bool` et `{:c}` vont à gauche par défaut, les nombres à droite. |
| `+` | `+` devant les nombres qui ne sont pas négatifs. |
| `#` | `0b`, `0o` ou `0x` devant un entier en base 2, 8 ou 16. |
| `0` | Des zéros après le signe et le préfixe, jusqu'à la largeur : `-0042`. |
| largeur | Le plus petit nombre d'octets. |
| `.précision` | Les décimales d'un flottant, le plus d'octets d'un `str`. |
| `b`, `o`, `x`, `X` | Un entier en base 2, 8 ou 16, `X` avec des chiffres en majuscules. |
| `c` | Un entier de 0 à 255, comme l'octet de ce code. |
| `e`, `E` | Un flottant en puissance de dix, comme `fmt::scientific`. |

Un flottant sans précision s'écrit avec ses décimales les plus courtes, comme `fmt::shortest`. Un trou qui ne peut pas être rempli arrête le programme comme `unwrap`, avec la place de l'appel de `format` : une valeur qui manque, un type sans `:format`, des réglages ou une lettre inconnus ou qui ne vont pas à la valeur, `{:c}` au-delà de 255, un flottant de plus de 1000 décimales, ou un `}` seul. Un message de plus de 200 octets, avec un long nom de type, est coupé et finit par `...`. `fmt::format_to` (`str text va_list args fn str ptr end sink ptr context str place`) donne chaque morceau de texte à `sink` avec `context`, comme le fait `io::printf` ; `place` est la place des erreurs, `here` ou celle que reçoit une fonction de `#pragma caller_place`.

## Écrire un type

Une valeur s'écrit par sa méthode `:format`, celle du model `fmt::Format` (voir [Models](models)) : `fn Point:format ptr fmt::Formatter f ptr Point self as … end`. Les entiers, les flottants, `bool`, `str` et `ptr` en ont une ; un type qui n'en a pas arrête le programme quand un trou le prend. La méthode écrit avec son `fmt::Formatter` :

| Mot | Pile | Effet |
| --- | --- | --- |
| `fmt::Formatter:write` | `str text ptr Formatter ->` | Écrit `text` tel quel. |
| `fmt::Formatter:pad` | `str text ptr Formatter ->` | Écrit `text` dans la largeur du trou, coupé à sa précision : à gauche, sauf si le trou dit autre chose. |
| `fmt::Formatter:spec` | `ptr Formatter -> Spec` | Les réglages du trou. |
| `fmt::Formatter:fail` | `str message ptr Formatter ->` | Arrête le programme avec la place de l'appel de `format` et `message`. |
