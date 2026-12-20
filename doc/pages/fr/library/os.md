# os

`addin "std/os"` touche au programme et à ce qui l'entoure. Ses mots sont dans `std::os`, et ceux qui peuvent échouer donnent un `Result` avec une [`std::sys::Error`](library/sys).

@example os

## Le processus

| Mot | Pile | Effet |
| --- | --- | --- |
| `os::exit` | `int code ->` | Arrête le programme avec le statut `code`, après les fonctions de `#pragma atexit`, qui écrivent le tampon de la sortie standard. Le système garde les 8 bits bas de `code`. |
| `os::pid` | `-> int` | Le numéro du processus. |
| `os::current_dir` | `ptr str::String target -> Result[bool,Error]` | Ajoute le chemin du dossier courant à `target`. |
| `os::set_current_dir` | `str path -> Result[bool,Error]` | Change le dossier courant, où commencent les chemins sans `/` au début. |
| `os::random` | `array uint8 buffer -> Result[bool,Error]` | Remplit `buffer` d'octets aléatoires du système, bons pour des clés et des mots de passe. |

## L'environnement

`#e` est la liste des variables, en `NAME=value`, voir [crt](library/crt). Ces mots la lisent et la changent :

| Mot | Pile | Effet |
| --- | --- | --- |
| `os::env` | `str name -> Option[str]` | La valeur d'une variable. |
| `os::set_env` | `str name str value -> Result[bool,Error]` | Donne une valeur à une variable. |
| `os::unset_env` | `str name -> Result[bool,Error]` | Retire une variable : `true` quand elle était là. |

Les chaînes que donnent `os::env` et `#e` sont valables jusqu'à ce que l'environnement change. Un nom vide ou qui contient `=`, et un octet nul dans un nom ou une valeur, donnent l'erreur `INVALID_ARGUMENT` ; `os::env` donne `none` pour un tel nom. Les changements valent pour ce programme et ceux qu'il lance, pas pour celui qui l'a lancé. Les fonctions C comme `getenv` ne les voient pas.
