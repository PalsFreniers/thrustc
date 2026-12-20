# fs

`addin "std/fs"` travaille sur les fichiers. Ses mots sont dans `std::fs`, le chemin vient en premier, et ils donnent un `Result` avec une [`std::sys::Error`](library/sys) : `try` et `unwrap` le prennent, voir [Option et Result](options).

@example files

## Fichiers entiers

| Mot | Pile | Effet |
| --- | --- | --- |
| `fs::read_file` | `str path ptr str::String target -> Result[uint,Error]` | Ajoute les octets du fichier à `target` : leur nombre. Sur une erreur, `target` reste comme elle était. |
| `fs::write_file` | `str path str text -> Result[bool,Error]` | Le fichier contient `text`, créé ou remplacé. |
| `fs::append_file` | `str path str text -> Result[bool,Error]` | Ajoute `text` à la fin du fichier, créé quand il n'existe pas. |

## Ouvrir

`path options fs::open` donne un `Result[fs::File,Error]`. Trois réglages sont prêts : `fs::to_read`, `fs::to_write`, qui crée le fichier ou le vide, et `fs::to_append`, qui le crée ou écrit à sa fin. Les autres partent de `fs::options`, qui ne permet rien, et des mots qui le suivent :

| Mot | Effet |
| --- | --- |
| `fs::reading` | Le fichier peut être lu. |
| `fs::writing` | Le fichier peut être écrit. |
| `fs::creating` | Il est créé quand il n'existe pas, avec les droits 0666 sans ceux de l'umask. |
| `fs::truncating` | Ses anciens octets partent ; il faut `fs::writing`. |
| `fs::appending` | Le fichier peut être écrit, et chaque écriture va à sa fin. |

Par exemple, `path fs::options fs::reading fs::writing fs::open` change un fichier sur place. Des réglages sans lecture ni écriture donnent l'erreur `INVALID_ARGUMENT`. Les programmes lancés par celui-ci ne reçoivent pas ses fichiers.

## fs::File

Un `fs::File` est un descripteur de fichier, son membre `fd`, sans tampon : chaque mot appelle le système. `file.fd reader :init` le lit par un [`io::Reader`](library/io), ligne par ligne par exemple, et `file.fd writer :init` l'écrit par un `io::Writer`, dont le `:flush` vient avant le `:close`.

| Mot | Pile | Effet |
| --- | --- | --- |
| `:read` | `array uint8 buffer File -> Result[uint,Error]` | Lit au plus `buffer.len` octets : le nombre lu, 0 à la fin. |
| `:write` | `str text File -> Result[bool,Error]` | Écrit tous les octets de `text` ; sur une erreur, une partie peut être écrite. |
| `:stat` | `File -> Result[fs::Stat,Error]` | Ce que le système sait du fichier. |
| `:close` | `File -> Result[bool,Error]` | Ferme le fichier. Son descripteur peut ensuite devenir un autre fichier : ne plus s'en servir. |

## Gérer les fichiers

| Mot | Pile | Effet |
| --- | --- | --- |
| `fs::exists` | `str path -> Result[bool,Error]` | Si le chemin mène à un fichier de n'importe quel type. Une erreur est un chemin que le système refuse de regarder. |
| `fs::stat` | `str path -> Result[fs::Stat,Error]` | Ce que le système sait du fichier ; un lien symbolique donne le fichier où il mène. |
| `fs::link_stat` | `str path -> Result[fs::Stat,Error]` | Pareil, avec un lien symbolique pris pour lui-même. |
| `fs::copy` | `str from str target -> Result[bool,Error]` | Copie les octets et les droits d'un fichier vers `target`, créé ou remplacé. Un fichier copié sur lui-même donne l'erreur `INVALID_ARGUMENT`. |
| `fs::rename` | `str from str target -> Result[bool,Error]` | Donne au fichier le chemin `target`, à la place du fichier qui y était. Deux systèmes de fichiers donnent l'erreur `CROSS_DEVICE`. |
| `fs::remove` | `str path -> Result[bool,Error]` | Supprime un fichier, un lien symbolique pour lui-même ; un dossier donne l'erreur `IS_A_DIRECTORY`. |

`fs::Stat` a les membres `size`, `kind`, `permissions` (les 12 bits de `chmod`), `modified` et `nanoseconds` (le dernier changement, depuis 1970), `device` et `inode` (les mêmes pour deux chemins d'un même fichier). Il faut Linux 4.11. `kind` est un `fs::Kind` : `FILE`, `DIRECTORY`, `LINK`, `PIPE`, `SOCKET`, `CHARACTER_DEVICE`, `BLOCK_DEVICE` ou `UNKNOWN`.

Un chemin est copié sur le tas pendant l'appel, pour le zéro que le système veut à sa fin. Un chemin avec un zéro à l'intérieur donne l'erreur `INVALID_ARGUMENT`, et une mémoire que le système refuse `OUT_OF_MEMORY`.
