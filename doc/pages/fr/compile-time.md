# Compilation

## Expressions compile-time

Les constantes, les tailles d'`alloc`, les valeurs des énumérateurs, `static_assert` et `#if` sont évalués pendant la compilation. Ils peuvent utiliser les littéraux, les constantes, les énumérateurs, les mots de pile, les opérateurs arithmétiques et de comparaison, les casts, `sizeof`, `alignof`, `offsetof`, `typeid`, `istype` et `offset`/`reset`. Les flottants sont évalués comme à l'exécution, et les chaînes ne se comparent qu'avec `=` et `!=`. Un opérateur défini par le programme ne peut pas être utilisé.

## Requêtes de disposition

| Mot | Empile |
| --- | --- |
| `sizeof <type>` | La taille du type en octets. |
| `alignof <type>` | Son alignement. |
| `offsetof <type> <membre>` | Le décalage d'un membre, `pos.x` pour un membre imbriqué. |

## static_assert

```text
static_assert "<message>" <expression> end
```

arrête la compilation avec le message quand l'expression vaut `false`. Il marche au niveau du fichier et dans les fonctions.

@example compile_time

@example assert_error

## istype

`istype <nom> <type>` empile `true` quand le nom (une constante, un `alloc`, un paramètre ou un binding) a ce type. Sur un binding de type `any`, la réponse est décidée une fois le type connu, et la branche fausse d'un `if` qu'il contrôle n'est pas compilée.
