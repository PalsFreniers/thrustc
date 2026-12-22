# Reprise sur un contexte vide (mis à jour le 2026-12-22)

À lire en premier. Ce fichier dit où en est le projet, quoi lire et quoi lancer ; les détails sont dans
les autres fichiers de `.claude-mem/`, qu'il ne faut pas recopier ici.

## Le projet en 5 lignes
- **thrust** : compilateur écrit en C3 (c3c 0.8.6, `~/.local/bin`) pour un langage à pile typé et compilé
  (famille Forth/Porth), fichiers `.thrt`. Il produit de l'IR LLVM puis appelle `c3c compile`.
- Un seul module C3 `thrust` : `src/` (~13 500 lignes), tests dans `test/`, doc bilingue dans `doc/pages/{en,fr}`.
- Lib standard en thrust dans `lib/std/` (~7 500 lignes, namespace `std`, un module par dossier ou fichier), copiée vers `build/lib`.
- Système de projet (`project.phrt`, `lock.phrt`), sous-commandes, serveur LSP (`--lsp`), plugins `editors/vim` et `editors/vscode`.
- Dépôt git, branche de travail `matser`, branche principale `main`.

## Règles de travail (détail : preferences.md, À RESPECTER)
- Répondre en **français**. Skill ponytail niveau full (le plus petit changement complet ; finir chaque
  réponse par 1–2 lignes : ce qui n'a pas été fait ou vérifié, et les risques).
- **Poser toutes les questions de conception** avec AskUserQuestion, groupées, en français, sans previews.
  Ne jamais deviner un choix du langage (syntaxe, messages, cas limites).
- **Timeout sur toute commande longue** (l'utilisateur a dû tuer une commande de plus de 6 min).
- Une étape = validée par l'utilisateur (« ok ») + tests au vert + **un seul commit**, message en anglais terminé par
  la ligne `Co-Authored-By` du modèle en cours.
- `git add -A ':!session.txt'` : **ne jamais commiter `session.txt`** (fichier de l'utilisateur, non suivi).
- Une ligne dans `journal.md` par étape : « En attente de validation. », remplacé par « Commité. » au commit.
- Toute fonctionnalité : test + doc en/ ET fr/ ; toute erreur : un code + une section `## E0xxx` en/fr.
- Une limite connue laissée dans le code porte un commentaire `shortcut: <limite>, <quand y revenir>`.

## Commandes utiles (depuis la racine du projet)
| But | Commande | Durée |
|-----|----------|-------|
| Compiler le compilateur | `timeout 280 c3c build` → `build/thrust` | ~8 s |
| Compiler les tests (c3c build ne le fait PAS) | `timeout 280 c3c test --test-filter nothing` → `build/testrun` | ~11 s |
| Toute la suite (**548/548** le 2026-12-22) | en 6 parts, voir workflow.md (d'un bloc : 832 s, plus que le timeout de 600 s d'une commande) | ~3 min 50 |
| Un test | `timeout 300 build/testrun --test-filter <sous-chaîne>` | |
| Réécrire les sorties attendues | `THRUST_BLESS=1 build/testrun --test-filter …`, puis relire `git diff` | |
| Test réseau (GitHub https/http) | `THRUST_NETWORK=1 build/testrun --test-filter over_the_network` | |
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

## Où on en est (2026-12-22)
Tout ce qui était prévu est fini et commité ; aucune étape en attente. Détails : `journal.md`.
- Diagnostics à la rustc (codes E01xx–E11xx, W…), `--explain`, reprise multi-erreurs ; LSP ; plugins vim et vscode.
- Langage : génériques (types, constantes, paquets), espaces de noms, `defer`, méthodes, models/traits, Option/Result,
  variadiques (`va_list`, `Cva_list`), `asm`, `#pragma atinit/atexit/keep/noreturn/caller_place`, blocs `test`/`assert`.
- Lib standard complète (S0 à S10) : crt, sys, io, fmt (dont `format`/`printf`), str, list, map, set, hash, fs, os, time, math, mem,
  option, check. Une page de doc par module dans `doc/pages/{en,fr}/library/`.
- Projets : `new`/`init`, `build`/`run`/`clean`/`test`/`update`/`fetch`, dépendances par chemin et git.
- Les points « PLUS TARD » de `chantier-diagnostics.md` sont tous réglés (confirmé par l'utilisateur le 2026-12-22) :
  ne pas les reproposer, lire la mention VÉRIFIÉ/RÉGLÉ qui suit chacun.

## Suite
Rien de planifié (le refactor des cellules, « une cellule = une valeur », est fait : voir la fin de `chantier-diagnostics.md`) : demander à l'utilisateur. Les limites acceptées sont dans le code : `grep -rn "shortcut:" src lib`.
