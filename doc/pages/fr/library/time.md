# time

`addin "std/time"` donne les durées, les horloges du système et les dates en UTC. Ses mots sont dans `std::time`. Une durée, un instant de l'horloge et un moment du calendrier ont chacun leur type : ils ne peuvent pas se mélanger.

@example time

## Durées

Une `time::Duration` est un nombre de nanosecondes, négatif ou non, jusqu'à environ 292 ans.

| Mot | Pile | Effet |
| --- | --- | --- |
| `time::nanoseconds`, `microseconds`, `milliseconds`, `seconds`, `minutes`, `hours` | `int64 n -> Duration` | La durée de `n` unités. |
| `:as_nanoseconds`, `:as_microseconds`, `:as_milliseconds`, `:as_seconds`, `:as_minutes`, `:as_hours` | `Duration -> int64` | Les unités entières de la durée ; le reste est perdu. |
| `time::sleep` | `Duration length ->` | Arrête le programme pendant `length`, même si des signaux arrivent entre-temps. Une durée négative ne fait rien. |

`+`, `-` et les comparaisons marchent sur deux durées, `*` et `/` sur une durée et un `int64`. Un résultat au-delà de la plus longue durée arrête le programme avec `std::time::Duration: the duration is out of range` et le code 101.

Sur les cibles 32 bits, un littéral n'est pas un `int64` : `5 @int64 time::seconds` marche sur toutes.

## Horloges

| Mot | Pile | Effet |
| --- | --- | --- |
| `time::instant` | `-> Instant` | Maintenant, sur une horloge qui ne fait qu'avancer, pour mesurer des durées. Sa valeur n'a pas d'autre sens. |
| `:elapsed` | `Instant -> Duration` | Le temps depuis l'instant. |
| `time::now` | `-> Time` | Maintenant, sur l'horloge du système, que son utilisateur peut changer. |

Un `time::Time` a les membres `seconds`, un `int64` depuis 1970-01-01T00:00:00Z, et `nanoseconds`, un `uint32` qui vient après elles, aussi avant 1970. Sur les deux types, `-` donne la `Duration` entre deux valeurs, `+` et `-` déplacent une valeur d'une `Duration`, et les comparaisons marchent.

## Dates

Une `time::Date` a les membres `year`, `month` (de 1 à 12), `day`, `hour`, `minute`, `second`, tous des `int`, et `nanoseconds`. Elle est en UTC : il n'y a ni fuseaux horaires, ni secondes intercalaires.

| Mot | Pile | Effet |
| --- | --- | --- |
| `:date` | `Time -> Option[Date]` | La date d'un moment, `none` hors des années 0 à 9999. |
| `:time` | `Date -> Option[Time]` | Le moment d'une date, `none` quand un membre est hors de ses bornes, comme le 30 février. |
| `time::format` | `Time moment array uint8 buffer -> str` | Écrit `2026-12-20T18:50:03Z` dans `buffer`, sans les nanosecondes : 20 octets, ou les premiers quand `buffer` est plus court. Un moment hors des années 0 à 9999 arrête le programme. |
| `time::parse` | `str text -> Option[Time]` | Le moment d'un texte en ISO 8601. |

`time::parse` lit la forme que `time::format` écrit, avec une fraction de seconde (`18:50:03.25Z`, les chiffres après le neuvième sont perdus) et un décalage à la place de `Z` (`18:50:03+01:00`). Tout autre texte donne `none` : sans `Z` ni décalage, avec une date qui n'existe pas, ou avec la seconde 60.
