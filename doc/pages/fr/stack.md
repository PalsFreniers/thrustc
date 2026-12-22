# La pile

Chaque mot prend ses arguments au sommet de la pile et y pousse ses résultats. Dans cette documentation, le *sommet* est la dernière valeur empilée, et les arguments d'un mot sont donnés dans l'ordre où ils sont empilés : `a b -` calcule `a - b`.

## Mots de pile

| Mot | Avant | Après |
| --- | --- | --- |
| `dup` | `a` | `a a` |
| `<>` | `a b` | `b a` |
| `_` | `a` | |
| `<+>` | `a b` | `a b a` |
| `<->` | `a b c` | `b c a` |
| `<<>>` | `a b c d` | `c d a b` |

Chaque lettre est une valeur, quel que soit son type : une struct, une `str` ou un `array` se déplace en entier. `flatout` la remplace par ses membres, voir [Structs, unions et tableaux](aggregates).

@example stack_words

## Arithmétique et logique

| Mots | Opération |
| --- | --- |
| `+ - * / %` | Addition, soustraction, multiplication, division, reste. |
| `<< >>` | Décalages. `>>` est arithmétique sur un type signé. Le nombre de bits est pris modulo la largeur. |
| `& \| ^` | Et, ou et ou exclusif bit à bit. Sur `bool`, et, ou et ou exclusif logiques. |
| `~` | Non bit à bit. |
| `!` | Non logique d'un `bool`. |
| `= != < > <= >=` | Comparaisons, elles empilent un `bool`. |
| `[+] [-]` | Maximum et minimum. |

@example arithmetic

L'arithmétique entière boucle sur elle-même. La division, le reste, le décalage à droite, les comparaisons, le maximum et le minimum suivent le signe du type. Les deux opérandes d'un opérateur doivent avoir le même type, ou l'un doit se convertir implicitement vers l'autre, voir [Types](types).

## Mots de mémoire

`,8 ,16 ,32 ,64` lisent un entier non signé de ce nombre de bits à l'adresse du sommet de pile, et `.8 .16 .32 .64` écrivent la valeur située sous l'adresse. Les lectures et écritures typées `,` et `.` sont décrites dans [Mémoire](memory).

## Appels système

Sous Linux, `call0` … `call6` font un appel système avec 0 à 6 arguments. Le numéro de l'appel est au sommet de la pile, son premier argument juste en dessous, et ainsi de suite. Ils empilent le résultat en `int`. Un argument est un entier ou une adresse : `flatout` donne la longueur et l'adresse d'une `str`.

```text
len data 1 SYS_WRITE call3   // write(1, data, len)
```
