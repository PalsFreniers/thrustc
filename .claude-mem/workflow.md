# Workflow

Lancer depuis la racine du projet (les tests utilisent des chemins relatifs).

- Compiler : `c3c build` → `build/thrust` (environ 6 s)
- Tests : `c3c test` (environ 21 s). État au 2026-12-10 : **342/342 passent**.
- Utiliser : `build/thrust -c -r fichier.thrt`, avec `-I doc/examples/lib` pour les exemples de la doc
- Doc : `doc/rundoc.sh`
- Sources de la stdlib C3 : `~/.local/lib/std/` (c'est là qu'il faut les lire, ne pas chercher ailleurs ;
  il existe aussi un `c3lsp` dans ~/.local/bin)

## Lancer les tests sans perdre de temps
- TOUJOURS mettre un `timeout` sur les commandes longues (une suite normale dure 10 à 20 s ; si elle dépasse,
  quelque chose ne va pas). Rediriger la sortie vers un fichier du scratchpad, puis lire seulement le `tail`.
- `c3c build` ne recompile PAS `build/testrun`. Pour le recompiler : `c3c test --test-filter <nom>`.
- Ensuite, lancer directement `build/testrun` (environ 10 s), éventuellement avec `--test-filter <sous-chaîne>`.
- Le lanceur de tests de C3 vérifie les fuites mémoire à chaque test : pas de globales allouées sur le tas
  (`ONHEAP`). Utiliser la mémoire temporaire et la remettre à zéro à chaque compilation.
- `THRUST_BLESS=1 build/testrun` réécrit les `.err` attendus avec la sortie obtenue
  (helper `expect_err` dans support.c3). Relire ensuite le diff avec git.
- `thrust -c fichier` écrit l'exécutable et le `.ll` À CÔTÉ de la source : utiliser `-o` vers le scratchpad.

## Tests (test/)
- support.c3 : helpers `parse_text`, `ir_of`, `build_and_run`, `execute`, `default_options`.
  Chemin d'include des tests : test/programs/lib.
- programs.c3 : test/programs/<nom>.thrt est compilé, exécuté, et sa sortie comparée à <nom>.out.
  Les autres targets linux passent par qemu-* quand il est installé, sinon le test est sauté sans bruit. qemu-user (paquet Debian, mode utilisateur, pas qemu-system) est installé depuis le 2026-12-10 : les 5 cibles tournent.
- diagnostics.c3 : test/errors/<nom>.thrt et .err (stderr exact, exit 1). Le binaire de test
  se relance lui-même via THRUST_DIAGNOSE=<source> (fail() fait exit). Autres variables :
  THRUST_TARGET, THRUST_DEFINES, THRUST_UNSAFE. Limite d'expansion à 20 dans ces tests.
- docs.c3 : tous les `@example` des pages en/ doivent se comporter comme montré, et fr/ doit
  lister exactement les mêmes exemples qu'en/.
- lexer/parser/preprocessor/lowering/intrinsics.c3 : tests unitaires (`@test`).

## Conventions
- Nouvelle fonctionnalité : test + page de doc en/ ET fr/ (sinon docs.c3 échoue) + exemple .thrt/.out.
- Nouveau diagnostic : test/errors/x.thrt + x.err + une ligne `expect_diagnostic` dans diagnostics.c3.
- Style C3 : tabulations, accolades sur leur propre ligne, fonctions courtes `=>`, mémoire temporaire (`tformat`, `tmem`).
- Format des erreurs : `fichier:ligne:col: ERROR: message` (backticks autour des noms).
