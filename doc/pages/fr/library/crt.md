# crt

`std/crt` démarre le programme, comme `crt1.o` et la bibliothèque C démarrent un programme C. Le compilateur l'ajoute à chaque exécutable, sans `addin` : il lit la ligne de commande et l'environnement, exécute les fonctions de `#pragma atinit`, appelle la fonction d'entrée, exécute celles de `#pragma atexit`, et arrête le programme avec le résultat de la fonction d'entrée.

@example command_line

| Mot | Pile | Effet |
| --- | --- | --- |
| `#v` | `-> array str` | Les arguments du programme, son nom en premier, comme `argv` en C. `#v.len` est leur nombre. |
| `#e` | `-> array str` | L'environnement du programme, en `NOM=valeur`. |

Les vues de `#v` et `#e` pointent sur les chaînes que le système a données au programme. Dans une bibliothèque, `#v` et `#e` sont ceux du programme qui la lie. Une bibliothèque liée par un programme C les remplit elle-même, avant les fonctions de `#pragma atinit`, avec les arguments que glibc, macOS et FreeBSD donnent aux fonctions de `.init_array` ; avec musl ou sous Windows, ils restent vides.

Sous Linux, `std/crt` définit `_start`, en assembleur pour chaque architecture, et les vues vivent sur la pile du démarrage. Sur un système avec une bibliothèque C, comme macOS ou Windows, il définit `main`, appelée par la bibliothèque C, et les vues vivent dans de la mémoire de `malloc`. Il donne aussi `memset`, `memcpy`, `memmove`, `memcmp` et `strlen` aux programmes sans bibliothèque C : LLVM les appelle pour les boucles qu'il reconnaît. `va_rebind` appelle son `std::crt::c_va_list`, donné aussi aux bibliothèques, voir [Fonctions variadiques](variadics). Sous Linux, le compilateur appelle ses `std::crt::index_out_of_bounds` et `std::crt::range_out_of_bounds` quand un indice de `at` ou une borne de `view` sort d'un tableau, voir [Structs, unions et tableaux](aggregates). Sur les cibles 32 bits, il donne `__udivdi3`, `__umoddi3`, `__divdi3` et `__moddi3`, qui divisent les entiers de 64 bits, et sur `linux-riscv32` les fonctions qui les convertissent en flottants et inversement, comme `__floatdidf`.

## Freestanding

Une cible sans système, comme `elf-x64` ou `wasm32`, n'a pas de démarrage : le programme, ou le code qui le lie, définit le sien. `--freestanding`, ou le réglage `freestanding` d'un projet, retire aussi `std/crt` sur les autres cibles, pour un programme qui définit son propre `_start`. Le compilateur lui donne ces noms :

| Nom | Effet |
| --- | --- |
| `thrust::main` | Appelle la fonction d'entrée, et donne son résultat. |
| `thrust::init` | Exécute les fonctions de `#pragma atinit`. |
| `thrust::fini` | Exécute les fonctions de `#pragma atexit`. |
| `thrust::argv`, `thrust::envp` | Les `array str` que lisent `#v` et `#e` ; rien ne les remplit sans `std/crt`. |

```thrust
// thrust compile --freestanding
addin "std/sys/linux"
use std

asm
  ".globl _start"
  "_start:"
  "  and rsp, -16"
  "  call begin"
end

#pragma export "begin"
fn begin as
  thrust::init
  thrust::main let int status in
    thrust::fini
    status sys::linux::exit
  end
end

fn main -> int as 0 end
```
