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

## Dossiers

@example directories

| Mot | Pile | Effet |
| --- | --- | --- |
| `fs::create_dir` | `str path -> Result[bool,Error]` | Crée un dossier, avec les droits 0777 sans ceux de l'umask. Un dossier qui existe donne l'erreur `ALREADY_EXISTS`. |
| `fs::create_dirs` | `str path -> Result[bool,Error]` | Crée un dossier et ceux d'avant qui n'existent pas ; n'avoir rien à faire n'est pas une erreur. |
| `fs::remove_dir` | `str path -> Result[bool,Error]` | Retire un dossier vide. |
| `fs::remove_all` | `str path -> Result[bool,Error]` | Supprime un fichier, ou un dossier avec tout ce qu'il contient. |
| `fs::read_dir` | `str path -> Result[fs::Dir,Error]` | Commence à lire un dossier. |
| `fs::Dir:next` | `ptr fs::Dir -> Result[Option[fs::Entry],Error]` | L'entrée suivante, `none` après la dernière. |
| `fs::Dir:close` | `ptr fs::Dir -> Result[bool,Error]` | Termine la lecture et rend sa mémoire. |

Une `fs::Entry` a un `name`, sans le chemin du dossier et valable jusqu'au prochain `:next`, et un `kind`, où un lien est un `LINK`. Les entrées viennent dans l'ordre du système, sans `.` ni `..`.

`fs::remove_all` supprime un lien symbolique, jamais ce où il mène, même quand un autre programme change les dossiers pendant ce temps. Il s'arrête à la première erreur, et ce qu'il a supprimé est perdu. `/` et les chemins qui finissent par `.` ou `..` donnent l'erreur `INVALID_ARGUMENT`, avant toute suppression. Il garde un descripteur de fichier par niveau : environ 1000 niveaux donnent l'erreur `TOO_MANY_FILES`.

## Chemins

Les mots de `std::fs::path` ne font que lire le texte d'un chemin, sans le système. Les `/` à la fin d'un chemin ne comptent pas.

| Mot | Pile | Effet |
| --- | --- | --- |
| `fs::path::join` | `str part ptr str::String target ->` | Ajoute `part` au chemin dans `target`, avec un seul `/` entre eux. Un `part` qui commence par `/` prend la place du chemin. |
| `fs::path::name` | `str path -> Option[str]` | La dernière partie : `b.txt` pour `/a/b.txt`. |
| `fs::path::parent` | `str path -> Option[str]` | Le chemin sans sa dernière partie : `/a` pour `/a/b.txt`, une chaîne vide pour `b.txt`. |
| `fs::path::extension` | `str path -> Option[str]` | Ce qui suit le dernier `.` de la dernière partie : `txt` pour `/a/b.txt`. `none` s'il n'y en a pas, et pour `.bashrc`. |

`/` et un chemin vide n'ont ni nom ni parent. Les chaînes rendues sont des parties de `path`.
