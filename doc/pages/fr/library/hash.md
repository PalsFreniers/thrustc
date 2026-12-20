# hash

`addin "std/hash"` donne les hachages des clés d'une [map](library/map) et d'un [set](library/set), qui l'incluent. Un type est une clé quand il a un opérateur `=` et une méthode `:hash`, qui donne ses membres à un `hash::Hasher` :

```text
fn Point:hash ptr hash::Hasher h Point self as h self.x :hash h self.y :hash end
```

Deux valeurs égales avec `=` doivent donner les mêmes octets au hasher. Les entiers, `bool` et `str` ont leur `:hash`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `:hash` | `ptr hash::Hasher h T self` | Donne la valeur à `h`. |
| `hash::new` | `-> hash::Hasher` | Un hasher avec la graine du programme. |
| `:write_u8` | `uint8 byte ptr hash::Hasher` | Ajoute un octet. |
| `:write_u64` | `uint64 value ptr hash::Hasher` | Ajoute les 8 octets de `value`, le plus bas d'abord. |
| `:write` | `str text ptr hash::Hasher` | Ajoute les octets de `text`, sans marque à leur fin. |
| `:finish` | `ptr hash::Hasher -> uint64` | Le hachage de ce qui a été écrit ; le hasher peut continuer après. |

Le hasher est SipHash-1-3. Le programme tire sa graine à son premier hachage, avec `getrandom`, pour que personne ne puisse préparer des clés qui tombent toutes ensemble et ralentissent une map. Un système qui ne donne pas d'octets aléatoires reçoit une graine tirée de son horloge et de l'adresse de la pile, qui peut se deviner. Un hachage change donc d'une exécution à l'autre : ne l'écrivez pas dans un fichier.
