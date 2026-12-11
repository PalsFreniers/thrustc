# Espaces de noms

## Déclaration

```text
namespace <nom> <déclarations> end
```

nomme les déclarations qu'il contient `<nom>::<déclaration>` : dans l'espace `geo`, `fn norm` déclare `geo::norm`. Toute déclaration peut être dans un espace de noms : fonctions, `extern`, structs, unions, enums, `type`, `alias`, constantes, macros, `alloc` globaux et génériques. Les espaces s'imbriquent, `geo::grid` est l'espace `grid` dans `geo`, et un espace peut être rouvert plus tard, dans le même fichier ou dans un autre. Un espace se ferme par `end` dans le fichier qui l'ouvre ; un fichier inclus par `addin` commence hors de tout espace.

@example namespaces

Dans un espace, ses noms et ceux des espaces qui l'entourent s'écrivent sans leur préfixe : `square` dans `geo` est `geo::square`. Un nom est cherché de l'espace le plus intérieur jusqu'aux noms globaux, donc une déclaration d'un espace cache une déclaration globale du même nom. Là où un type s'écrit, seuls les types comptent : une fonction `str` d'un espace ne cache pas le type `str`. Les autres noms s'écrivent en entier, comme `geo::norm` ; `geo::Point`, `geo::Mode::READ`, `geo::max[int]`, `,geo::Point.x` et `@geo::Point` marchent comme les noms sans espace.

Une fonction est nommée avec son espace dans l'IR LLVM, `geo::norm`. Un `extern` garde le nom de sa fonction C : `extern puts` dans `libc` s'écrit `libc::puts`, et reste `puts` pour l'éditeur de liens.

## use

```text
use <espace>
use <espace> as <alias>
```

`use geo` permet d'écrire les noms de `geo` sans leur préfixe. Les noms des espaces qui entourent passent d'abord, puis les noms globaux, puis ceux des espaces ouverts par `use` ; un nom trouvé dans deux espaces ouverts par `use` est une erreur, et s'écrit en entier. `use geo::grid as g` donne plutôt le nom `g` à l'espace : `g::cells` est `geo::grid::cells`. Un `use` vaut jusqu'au `end` de l'espace où il est écrit, sinon jusqu'à la fin de son fichier : il n'atteint ni les fichiers qui l'incluent ni ceux qu'il inclut. Les instances d'une générique voient les `use` et les espaces de sa déclaration.

## private

`private` devant une déclaration d'un espace la rend visible seulement par le code de cet espace et des espaces qu'il contient. `use` n'ouvre pas les noms privés. Les instances d'une générique de l'espace peuvent les utiliser, où qu'elles soient créées.
