# Reprise sur un contexte vide (écrit le 2026-12-11)

À lire en premier. Ce fichier dit où en est le projet, quoi lire et quoi lancer ; les détails sont dans
les autres fichiers de `.claude-mem/`, qu'il ne faut pas recopier ici.

## Le projet en 5 lignes
- **thrust** : compilateur écrit en C3 (c3c 0.8.6, `~/.local/bin`) pour un langage à pile typé et compilé
  (famille Forth/Porth), fichiers `.thrt`. Il produit de l'IR LLVM puis appelle `c3c compile`.
- Un seul module C3 `thrust` : `src/` (~10 800 lignes), tests dans `test/`, doc bilingue dans `doc/pages/{en,fr}`.
- Lib standard en thrust dans `lib/std/` (namespace `std` : `sys`, `mem`, `option`, `testing`), copiée vers `build/lib`.
- Système de projet (`project.phrt`, `lock.phrt`), sous-commandes, serveur LSP (`--lsp`), plugins `editors/vim` et `editors/vscode`.
- Dépôt git, branche de travail `matser`, branche principale `main`.

## Règles de travail (détail : preferences.md, À RESPECTER)
- Répondre en **français**. Skill ponytail niveau full (le plus petit changement complet ; finir chaque
  réponse par 1–2 lignes : ce qui n'a pas été fait ou vérifié, et les risques).
- **Poser toutes les questions de conception** avec AskUserQuestion, groupées, en français, sans previews.
  Ne jamais deviner un choix du langage (syntaxe, messages, cas limites).
- **Timeout sur toute commande longue** (l'utilisateur a dû tuer une commande de plus de 6 min).
- Une étape = validée par l'utilisateur (« ok ») + tests au vert + **un seul commit**, message en anglais terminé par
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- `git add -A ':!session.txt'` : **ne jamais commiter `session.txt`** (fichier de l'utilisateur, non suivi).
- Une ligne dans `journal.md` par étape : « En attente de validation. », remplacé par « Commité. » au commit.
- Toute fonctionnalité : test + doc en/ ET fr/ ; toute erreur : un code + une section `## E0xxx` en/fr.
- Une limite connue laissée dans le code porte un commentaire `shortcut: <limite>, <quand y revenir>`.

## Commandes utiles (depuis la racine du projet)
| But | Commande | Durée |
|-----|----------|-------|
| Compiler le compilateur | `timeout 280 c3c build` → `build/thrust` | ~8 s |
| Compiler les tests (c3c build ne le fait PAS) | `timeout 280 c3c test --test-filter nothing` → `build/testrun` | ~11 s |
| Toute la suite | `timeout 900 build/testrun 2>&1 \| grep -a "FAIL\|Test Result" \| tail` | ~16 s, **418/418** |
| Un test | `timeout 300 build/testrun --test-filter <sous-chaîne>` | |
| Réécrire les sorties attendues | `THRUST_BLESS=1 build/testrun --test-filter …`, puis relire `git diff` | |
| Test réseau (GitHub https/http/ssh) | `THRUST_NETWORK=1 build/testrun --test-filter over_the_network` | |
| État récent | `git log --oneline \| head -20` ; `tail -15 .claude-mem/journal.md` | |
| Raccourcis laissés dans le code | `grep -rn "shortcut:" src lib` | |
| Aide de la CLI | `build/thrust --help` ; `build/thrust --explain E1104` | |

Pièges : la sortie du shell commence par un avertissement de zoxide (à ignorer) ; valgrind ne marche pas
ici (pas de symboles glibc) : `c3c build --sanitize=address` remplace `build/thrust` (l'option `-o` est
ignorée), à refaire en build normal après. Le lanceur de tests de C3 signale toute mémoire du tas encore
allouée à la fin d'un test.

## Quoi lire en priorité
1. `.claude-mem/preferences.md`, puis `workflow.md` (tests, conventions) et `projet.md` (architecture, fichier par fichier).
2. `tail -20 .claude-mem/journal.md` : les dernières étapes, avec leurs détails techniques.
3. Selon la tâche : `src/parser.c3` (point d'entrée `parse_source`, `new_parser`), `src/diag.c3`
   (`Compilation`, `fail`/`report`/`note`/`help`), `src/codes.c3` (codes d'erreur), `src/project.c3`
   (projets, dépendances, verrou), `src/lsp.c3`, `src/main.c3` (CLI, `Options`).
4. Pour écrire du thrust : `lib/*.thrt`, `doc/pages/en/*.md`, `test/programs/*.thrt`.
5. La stdlib C3 se lit dans `~/.local/lib/std/` (pas ailleurs).
`chantier-diagnostics.md` garde toutes les **décisions de conception** prises avec l'utilisateur
(diagnostics, LSP, génériques, espaces de noms, mémoire, méthodes, Option/Result, projets) : le relire avant
de toucher à l'une de ces parties.

## Où on en est (2026-12-11)
Fini, commité :
- Diagnostics à la rustc (codes E01xx–E11xx, `[HELP]`, `--explain`, reprise multi-erreurs, `--error-limit`).
- LSP : diagnostics, définition, survol, complétion, conscient des projets ; plugins vim et vscode.
- Langage : génériques, espaces de noms, `defer`, méthodes, Option/Result (`try`, `unwrap`), blocs `test`/`assert`.
- Projets : `new`/`init`, `build`/`run`/`clean`/`test`/`update`/`fetch`, dépendances par chemin et git
  (verrou, `version` exigée façon cargo, `link_arg` transmis, conflits = E1104).
- Les points ouverts de `chantier-diagnostics.md` sont tous fermés (R1–R5, dernier commit `1944896`).
- `test/libRepo` : petite lib avec son propre git (ignorée par le dépôt), poussée sur
  github.com/PalsFreniers/thrustlibrepotest (branche `matser`, tag `v1`) pour le test réseau.

## Prochaines étapes prévues
1. **Lib standard complète** : plan et décisions dans `chantier-diagnostics.md` (section « Chantier lib standard »). Ancien point :
   d'abord : API, `io::print` pour quels types, écriture sur fd, tampons, erreurs, plateformes). Ensuite le
   modèle de `thrust new` doit afficher un hello world avec `io::print` (aujourd'hui `main` vide, cf. P3).
   Les helpers de la doc (`doc/examples/lib/io.thrt` : puts/print/print_uint) et de `test/programs/lib`
   pourraient alors être remplacés par la vraie lib.
2. La lib standard aura aussi des fonctions d'assertion (le mot `assert` reste réservé aux blocs `test`).
3. Plus tard : traits / POO (la syntaxe `[T: Ordered]` est réservée pour les génériques).

## Limites connues, non traitées
- Le corps d'un `define` de projet est prétraité pour l'hôte, pas pour la cible.
- La complétion LSP dans `project.phrt` découpe les mots sur les espaces ; pas de cache de projet dans le LSP.
- `thrust test` ne tourne que sur l'hôte.
- Versions : pas de pré-release (`1.0.0-beta` refusée), pas d'opérateurs `<`, `>`, `<=`.
- Une branche git absente affiche aussi le `fatal:` de git avant l'erreur de thrust.
- Le `.vsix` de `editors/vscode` n'a pas été reconstruit depuis l'ajout des `.phrt`.
- Le LSP garde les documents ouverts jusqu'à sa sortie (petite fuite signalée par ASan, ancienne).
