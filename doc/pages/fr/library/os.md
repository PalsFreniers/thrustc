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

## Les arguments

`#v` est la liste des arguments, voir [crt](library/crt). `os::args` les lit un par un et reconnaît les options :

```thrust
addin "std/io"
addin "std/os"
use std

// Prend `-v` ou `--verbose`, `-o` ou `--output` avec un fichier, et des fichiers.
fn main -> int as
  os::args let os::Args all in
    true during go
      addrof all :next let option::Option[os::Arg] found in
        if found.present go
          found.value let os::Arg a in
            if "v" "verbose" a :is go
              "verbose" :println
            else if "o" "output" a :is go
              addrof all :value let option::Option[str] file in
                if file.present ! go "a file must follow --output" :eprintln 2 os::exit end
                "output " :print file.value :println
              end
            else if a.kind os::ArgKind::PLAIN = go
              "file " :print a.text :println
            else
              "unknown argument: " :eprint a.text :eprintln 2 os::exit
            end end end
          end
        end
        found.present
      end
    end
  end
  0
end
```

| Mot | Pile | Effet |
| --- | --- | --- |
| `os::args` | `-> os::Args` | Les arguments du programme, sans son nom. |
| `os::Args:next` | `ptr os::Args -> Option[os::Arg]` | L'argument suivant, `none` à la fin. |
| `os::Args:value` | `ptr os::Args -> Option[str]` | La valeur de l'option que `:next` vient de donner, `none` quand rien ne la suit. |
| `os::Arg:is` | `str short str long os::Arg -> bool` | Si l'argument est l'option `-short` ou `--long` ; un nom vide n'en est aucune. |

Un `os::Arg` a un `text` et un `kind`, un `os::ArgKind` :

| Sorte | Arguments | Texte |
| --- | --- | --- |
| `SHORT` | `-v` ; `-abc` vaut `-a`, `-b` puis `-c`. | `v` |
| `LONG` | `--verbose` | `verbose` |
| `PLAIN` | Les autres, `-` seul, et tout ce qui suit `--`. | L'argument entier. |
| `UNEXPECTED` | La valeur de `--verbose=value`, quand le programme ne l'a pas prise avec `:value`. | `value` |

La valeur d'une option est dans son propre argument, `--output=file` et `-ofile`, ou c'est l'argument suivant, quel qu'il soit : dans `--output -v`, la valeur est `-v`. Seul le programme sait quelles options prennent une valeur : il appelle `:value` pour elles, avant le prochain `:next`. C'est lui qui écrit les erreurs et l'aide.

## Lancer des programmes

@example command

`os::command` donne un `os::Command`, dont les textes sont copiés. Aucun shell ne les lit : un argument avec une espace ou une `*` arrive tel quel.

| Mot | Pile | Effet |
| --- | --- | --- |
| `os::command` | `str program -> os::Command` | Le programme à lancer. Sans `/` dans son nom, il est cherché dans les dossiers de la variable `PATH`. |
| `:arg` | `str text ptr os::Command ->` | Ajoute un argument. |
| `:dir` | `str path ptr os::Command ->` | Lance le programme dans un autre dossier. Un nom comme `./tool` est alors cherché là. |
| `:run` | `ptr os::Command -> Result[os::Status,Error]` | Lance le programme et attend sa fin. |
| `:capture` | `ptr str::String output ptr str::String errors ptr os::Command -> Result[os::Status,Error]` | Pareil, et ajoute aux deux chaînes ce que le programme écrit sur sa sortie standard et sur sa sortie d'erreur. |
| `:spawn` | `ptr os::Command -> Result[os::Process,Error]` | Lance le programme sans attendre. |
| `os::Process:wait` | `os::Process -> Result[os::Status,Error]` | Attend la fin du programme, une seule fois. |
| `os::Command:free` | `ptr os::Command ->` | Rend la mémoire de la commande. Une commande peut être lancée plusieurs fois avant. |

Le programme a l'entrée, la sortie et l'erreur standard de celui-ci, son dossier courant, et son environnement avec les changements de `os::set_env`. Ce que celui-ci a écrit est encore dans son tampon : appeler `io::flush` avant, pour que cela sorte en premier. Les autres fichiers que ce programme a ouverts avec [fs](library/fs) ne sont pas donnés.

Un `os::Status` a deux `int`, et `:success` vaut `true` quand `code` vaut 0 :

| Membre | Valeur |
| --- | --- |
| `code` | Le statut du programme, de 0 à 255, ou 128 plus le signal quand un signal l'a arrêté, comme dans un shell. |
| `signal` | Le signal qui l'a arrêté, sinon 0. |

Un programme qui ne démarre pas est une erreur, pas un statut : `NOT_FOUND` quand lui ou son dossier n'existe pas, `PERMISSION_DENIED` quand il ne peut pas être lancé, `INVALID_ARGUMENT` quand un texte contient un octet nul. Un script a besoin d'une première ligne comme `#!/bin/sh`.
