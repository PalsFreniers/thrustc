# thrust : vue d'ensemble

Compilateur écrit en **C3** (c3c 0.8.6 dans ~/.local/bin) pour **thrust**, un langage à pile
typé et compilé (famille Forth/Porth). Fichiers source `.thrt`. Il génère de l'IR LLVM (`.ll`),
puis appelle `c3c compile <ll>` pour produire l'exécutable. Pas de runtime ni de libc par défaut.
Tout est dans un seul module `thrust`. src ~10 800 lignes (2026-12-11). Dépôt git (branche `matser`).

## Pipeline
`main.c3` (CLI) → `parse_file` (parser.c3) → lexer + préprocesseur → `Program` (liste d'`Op`)
→ `check_entry` (unit.c3) → `generate` (unit.c3) → `Lowerer` (lower.c3/ir.c3) produit l'IR
→ `build()` lance c3c → option `-r` pour exécuter le résultat.
Les vérifications de type de la pile se font pendant le lowering (simulation de la pile, `Cell`/`Stack`).

## Fichiers src/
- main.c3 : struct Options, parsing de la CLI (`thrust [opts] -c [opts] file.thrt`), build via c3c
- syntax.c3 : DataType (typedef uint, 16 types natifs, TypeInfo jusqu'à 2048 types), Keyword, TokenKind, Token
- lexer.c3 : tokens, parse_int/parse_real, unescape, liste des directives `#…`
- preprocessor.c3 : #if/#ifdef/#pragma, include, Pending (pragmas en attente), noms prédéfinis, version 0.1.0
- parser.c3 : Parser, Symbol/Field/Member, mots, mots-clés, blocs if/during/end
- definitions.c3 (le plus gros, 895 lignes) : eval à la compilation, alloc/const/static_assert/istype,
  bindings let/peek, accès aux membres, define (macros), struct/type/alias, types de fonction
- arrays.c3 : tableaux, slices, vues, `at`, bornes (pack/restore côté Lowerer)
- enums.c3 : enum/flags, valeurs automatiques
- generics.c3 : fonctions/structs/unions génériques (Generic, instances, bind/unbind, lookup)
- namespaces.c3 : namespace/use/private, Parser.find (résolution des noms), declare (nom qualifié), Names (contexte sauvé par fichier et par générique)
- lsp.c3 : serveur `--lsp` (diagnostics, définition, survol, complétion)
- operators.c3 : opérateurs utilisateur (`operator`, `strict`), accesseurs, `operator at`, mangling ; generic_operators.c3 : `operator[T]`
- intrinsics.c3 : enum Intrinsic (mot, nombre d'éléments dépilés)
- stack.c3 : Cell, Stack, Signature, conversions, repli de constantes (fold), result_type
- program.c3 : OpKind, Op, Function, Variable, Constant, Program
- lower.c3 : Lowerer.run/lower_op, sauts, appels, retours, assemble
- ir.c3 : Lowerer (temporaires, casts, opérations, load/store, syscalls par architecture)
- unit.c3 : Unit (déclarations, debug info, point d'entrée), check_entry, generate
- target.c3 : table TARGETS (linux/bsd/macos/windows/wasm/elf…), host_target_name
- flowgraph.c3 : export dot (`-cf`)
- diag.c3 : `Compilation` (diagnostics, sources, reprise, limite), note/warn/report/fail/help/die, affichage trié + bilan
- codes.c3 : enum Code, pages d explication ($embed) ; options.c3 : lecture des options
- project.c3 : project.phrt/lock.phrt, cibles, Resolver (dépendances chemin/git), new/init/build/run/test/update/fetch
- tests.c3 : blocs `test`/`assert`, lanceur généré ; defer.c3, methods.c3 : `defer`, méthodes
- hooks.c3 : `#pragma atinit`/`atexit` (résolution après le fichier, tables llvm.global_ctors/dtors, `thrust::fini`)
- asm.c3 : blocs `asm` (dans une fonction : AsmBlock, opérandes nommés, `{nom}` → $N, contraintes LLVM ; hors fonction : Program.module_asm)

## Le langage, en bref
Mots-clés : fn as -> end ret, if elif else, during … go … end (boucle), define (macro),
addin (include), alloc, const, offset/reset, static_assert, struct union enum type alias,
let/peek … in, istype, at, funcall, operator strict, addrof sizeof offsetof alignof, extern, null true false,
namespace … end, use [as], private.
Exemple : `fn main -> int as "Hello\n" puts 0 end`.

## Documentation (doc/)
Site statique bilingue en/fr : doc/pages/{en,fr}/*.md, nav.json, server.js (`doc/rundoc.sh`, Node, port 8000).
Une ligne `@example <nom>` dans une page renvoie à doc/examples/<nom>.thrt avec soit `.out` (sortie
attendue) soit `.err` (diagnostic attendu). Helpers puts/print/print_uint : doc/examples/lib/io.thrt.
