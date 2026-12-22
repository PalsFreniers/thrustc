# Chantier : diagnostics (préparation de --lsp)

Objectif final : un flag `--lsp` qui fait tourner le compilateur comme serveur LSP.
Première étape : améliorer les diagnostics. Décisions de l'utilisateur (2026-12-10) :

- Diagnostics stockés comme des données (gravité, plage, message, notes liées) ; le processus ne
  doit plus faire exit au milieu de l'analyse.
- Plusieurs erreurs par compilation. Reprise : au niveau d'une définition de premier niveau pendant
  le parsing (saut jusqu'à son `end` ou jusqu'au prochain fn/struct…), et au niveau d'une fonction
  pendant le typage/lowering. Mécanisme prévu : setjmp/longjmp (std::libc) pour garder les ~193 `fail()`.
- Format terminal : `[ERROR] file:line:col => message` (et `[WARNING]`, `[NOTE]`).
  Rendu B : extrait de code + soulignement `^~~` seulement sous ERROR/WARNING, les notes sur une ligne.
  Couleurs comme gcc/clang (rouge/jaune/cyan gras), seulement si stderr est un tty, NO_COLOR respecté.
- Plage = le token entier (la longueur du token donne la fin). Colonnes en octets dans le compilateur ; la conversion
  en UTF-16 se fera dans la couche LSP.
- Limite : 20 erreurs par défaut, `--error-limit <n>` (option globale), pas de limite en mode --lsp.
- Ligne de bilan à la fin : `2 errors, 1 warning` (présente aussi dans les .err).
- Revoir le texte des messages : proposer la liste à l'utilisateur AVANT de modifier.

## Étapes (chacune validée par l'utilisateur, tests au vert, un commit)
1. Diagnostics en données + nouveau format + extrait + couleurs + bilan  ← fait, commité
   (die() reste `[ERROR] message` sans bilan pour les erreurs de la CLI ; main absent = E0901 : réglé)
2. Reprise sur plusieurs erreurs + --error-limit + tri par position  ← fait, commité
   Décisions : limite atteinte → `[NOTE] too many errors, stopping now (use --error-limit to raise the limit of N)`
   sans position, non compté ; `--error-limit 0` = pas de limite ; ~5 nouveaux tests multi-erreurs ;
   montrer à l'utilisateur les .err qui gagnent une erreur après le bless.
3. Texte des messages + aide au développeur « à la Rust »  ← fait (toutes les catégories ont leur page)
   « Style Rust » = le CONTENU (conseils pour corriger, suggestions, codes, --explain), PAS le rendu graphique :
   on garde `[ERROR] file:line:col => message` + extrait (rendu B).
   Validé par l'utilisateur : G1 positions (main absent, signature coupée), G2 piles/notes (`nothing`,
   notes boucle/branche, fin de fonction, « N more expansions »), G3 contexte (argument N de `f`, valeurs attendues /
   présentes, redéfinition, dossiers fouillés), G4 cohérence (voir liste dans la conversation du 2026-12-10),
   G5 suggestions `did you mean` (distance ≤ 2) pour les mots, types et membres.
   Codes : `[ERROR E0042] file:l:c => msg`, numérotés par catégorie (E01xx lexer/préproc, E02xx définitions/syntaxe,
   E03xx types/pile, E04xx tableaux/mémoire…, warnings W0xxx). `thrust --explain E0042` pour TOUTES les erreurs et warnings.
   Explications : anglais seulement dans le compilateur ; anglais + français dans la doc.
   Bilan : style rustc, ligne SANS étiquette : `aborting due to 2 previous errors; 1 warning emitted`, ou `1 warning emitted`.
   Conseils : nouvelle étiquette `[HELP]` (vert), après les notes ; avec position + extrait si le conseil vise un endroit,
   sinon `[HELP] message`. En LSP : correction rapide.
   Relecture PAR LOTS : un lot par catégorie de codes, un commit par lot, validation de l'utilisateur entre deux lots.
   Doc : une page « Errors » + une SOUS-PAGE par catégorie (en + fr) ; le menu de doc/server.js est plat
   aujourd'hui, il faut l'étendre (slugs `errors/<catégorie>` indentés). `--explain` reprend la section anglaise
   `## E0xxx` des pages (intégrées via $embed).
   Lot 3b validé (2026-12-10) : 9 catégories calquées sur les chapitres de la doc :
   E01 préprocesseur+lexique, E02 syntaxe+blocs, E03 définitions+noms (+let/peek), E04 pile+types, E05 mémoire+agrégats,
   E06 enums, E07 opérateurs+pointeurs de fonction, E08 compile time, E09 programme+cibles.
   Warnings : W + même catégorie (W0101…), dans la même sous-page. Explication = `## E0101: titre`, texte, bloc
   ```thrust fautif, correction ```thrust ; les DEUX blocs testés (le fautif produit son code, la correction compile
   sans diagnostic). `--explain` : mise en forme légère, titre en gras, on GARDE les ``` (code en couleur si tty).
   Plan : 3a = G1–G5 + [HELP] + bilan rustc (fait, commité) ; 3b = codes + --explain + pages doc + lot E01 (fait, commité) ; 3c… = les autres catégories.
   Suggestions : distance de Damerau (une interversion = 1), au plus 2, moins pour les mots courts, jamais autant que de lettres.
Puis : --lsp.
- Doc du format des erreurs (format, couleurs, NO_COLOR, bilan, --error-limit) : faite (cli.md, section Errors and warnings).

## Comment marche la reprise (étape 2)
- `compilation.recovery` (JmpBuf*, diag.c3) : `abort_compilation()` y fait un longjmp, ou exit s'il est null.
  Points de reprise : parse_source (parser.c3), chaque fonction dans generate (unit.c3), check_entry.
- Parser.depth : compte les blocs ouverts par les mots lus DANS LES FICHIERS (Parser.track, appelé dans next()),
  pas par les mots rejoués (macros, unread, buffers). `recover()` saute jusqu'au retour à 0, s'arrête plus tôt
  sur une déclaration de premier niveau (re-lue via unread, depth remis à 1/0), puis avale les `end` orphelins.
- Function.failed : la fonction reste déclarée (pas de cascade chez ses appelants), elle n'est pas compilée.
- Les erreurs du lexer et du préprocesseur doivent avancer dans le texte, sinon la reprise boucle
  (Lexer.fail_after, Parser.unclosed vide les #if ; un #if est empilé avant l'évaluation de sa condition).
- generate() termine par `if (has_errors()) abort_compilation();` → pas de .ll en cas d'erreur.
- Affichage : `emit` ne fait que stocker. `print_diagnostics()` trie par fichier (ordre de première apparition),
  ligne et colonne, chaque erreur avec ses notes, puis le bilan, puis vide la liste. Décision de l'utilisateur :
  trier par position (2026-12-10). Une note sans fichier est une ligne brute (« too many expansions »).

## Codes et explications (lot 3b)
- src/codes.c3 : `enum Code (String id)` (plus de NONE : tout fail/report/warn exige un Code ; Diagnostic.code = id texte, vide pour note/help/internal_error),
  `CATEGORY_PAGES` (une page par catégorie, dans l'ordre E01, E02…) et `EXPLANATIONS` ($embed des pages ANGLAISES,
  chemin relatif à src/ : "../doc/pages/en/errors/<page>.md"). Ajouter une catégorie = ajouter aux DEUX listes.
- Appels : `fail(token, CODE, fmt…)`, `report`, `warn`, `fail_at`, `report_at` ont le code en 2e argument ;
  `help("…")` sans position après les notes.
- Pages : doc/pages/{en,fr}/errors.md (index, tableau des catégories à compléter) + errors/<page>.md ;
  nav.json liste `errors/<page>` ; server.js gère les sous-pages (<base href="/lang/">, classe `sub`).
- Section : `## E0101: titre`, texte, ```thrust fautif, phrase, ```thrust correction. test/explain.c3 vérifie :
  chaque code expliqué en en+fr, codes dans la bonne page, blocs fr == blocs en, fautif → son code, correction propre.
- Méthode : écrire la page en, vérifier les exemples avec la CLI, puis générer la page fr par un script qui recopie
  les blocs de code et traduit la prose (dict code → titre, intro, phrase de correction).
- Vocabulaire fr des pages d'erreurs : suivre la doc fr existante (binding, struct, enum, alloc, warning).
- Les 4 « … is not available here » (lower.c3) passent par internal_error() : « internal error: … » sans code + help « bug du compilateur ».
- Codes : E01 préprocesseur, E02 syntaxe, E03 noms, E04 pile/types, E05 mémoire, E06 enums, E07 opérateurs/pointeurs de fonction, E08 compilation, E09 programme/cibles ; W + catégorie. Nouvelle erreur = code dans la bonne catégorie + section en+fr (test/explain.c3 l'exige).

## Chantier --lsp (décisions du 2026-12-10)
- Fonctionnalités v1 : diagnostics + survol (hover) + aller à la définition + complétion.
- Recompiler à chaque modification (texte non enregistré, sync complète), sans génération de code machine.
- Options de compilation : arguments de `thrust --lsp` (-I, -D, --target, -e…), rien d'autre.
- Éditeurs : config documentée pour VS Code (petite extension client), Neovim, Helix, + serveur conforme pour les autres.
- L'utilisateur utilise surtout **Vim** : veut un plugin Vim (syntaxe, détection de type/indent, …) SANS client LSP automatique.
- JSON : std::encoding::json de la stdlib C3 (~/.local/lib/std/encoding/json.c3).
- diag.c3 : `Compilation` (arène propre, sur l allocateur libc pour que les tests ne la comptent pas comme fuite) atteinte par le pointeur `compilation` ; `begin_compilation` (dans new_parser, editor_options, @init) libère la précédente. Les textes sont COPIÉS dedans (`add`, `add_source`) ; `copy_diagnostics()` les recopie en tmem (project_diagnostics du LSP).
- Ordre : L1 serveur + diagnostics, L2 définition, L3 survol, L4 complétion, L5 éditeurs (editors/vim, editors/vscode, configs Neovim/Helix dans la doc) + doc.
- Plugin Vim (editors/vim/) : syntaxe + ftdetect, indentation, réglages filetype (commentaires //, matchit). PAS de :make/quickfix, PAS de client LSP auto.

## Chantier génériques (décidé le 2026-12-10)
- Génériques pour fonctions + structs/unions (pas opérateurs ni alias). Monomorphisation.
- Syntaxe crochets collés : `fn max[T] T a T b -> T as … end`, `struct Pair[A,B] A first B second end`, usage `Pair[int,float64]`, appel `1 2 max[int]` : TOUJOURS explicite (pas de déduction).
- Arguments composés en notation des casts : `List[ptr(int)]`, `List[array(int)]`, sinon alias.
- Vérification à chaque instanciation (pas de contraintes) ; erreurs avec note d'instanciation. Garder la place pour des traits futurs (`[T: Ordered]`) quand viendra la POO.
- Ensuite, étapes séparées dans cet ordre : espaces de noms, mémoire dynamique + defer, méthodes, Option/Result.

## Chantier espaces de noms (décisions 2026-12-10)
- Bloc `namespace io … end`, plusieurs par fichier, imbricables.
- Accès `io::print` (même séparateur que les enums), marche avec génériques `io::max[int]`.
- Ouverture `use io` + alias `use io as i` (`i::print`).
- Visibilité : mot-clé `private` (visible seulement dans son espace).
- Portée de `use` : jusqu'au `end` du bloc namespace où il est écrit, sinon fin du fichier (ne fuit pas par addin).
- `extern` dans un namespace : nom thrust qualifié (`libc::puts`), nom C inchangé.

## Chantier mémoire dynamique + defer (décisions 2026-12-10)
- Allocateur en thrust dans la lib standard (`namespace mem`, fichier lib/mem.thrt), sur mmap (call6) ; le compilateur n'ajoute que `defer`.
- Tas général (liste de blocs libres) + arènes.
- API typée (génériques `mem::new[T] -> ptr T`, `mem::array[T] n -> array(T)`, `mem::free[T]`) au-dessus de la brute (`mem::alloc size -> ptr`, `mem::resize`, `mem::release`) ; arènes mêmes formes.
- Échec d'allocation : rend `null`.
- `defer <mots> end` : à la sortie du bloc où il est écrit (if/during/let/fonction, aussi par `ret`), ordre inverse ; pile neutre (erreur sinon).
- Lib standard : sources dans `lib/` (racine), copiée vers `build/lib/` ; recherche : -I, puis `<dossier du binaire>/lib`, puis /usr/lib/thrust/, puis ~/.local/lib/thrust/.
- Étapes : D1 defer, D2 emplacement lib, D3 mem.

## Chantier méthodes (décisions 2026-12-10)
- Déclaration `fn Point:norm ptr Point self -> int as … end` : fonction normale, receveur = paramètre explicite au nom libre.
- Appel `:norm` résolu d'après le type du receveur sur la pile (à la traduction, comme les opérateurs) ; `Point:norm` = appel direct.
- Receveur `ptr Point` ou `Point` au choix de la méthode, correspondance stricte : struct à plat vers `ptr` = erreur, `ptr` vers copie = erreur.
- Méthodes des structs génériques (`fn List[T]:push`) dans cette étape.
- Receveur = DERNIER paramètre (au sommet de la pile) : `fn Point:scale int k ptr Point self`, appel `3 p :scale`.
- Instanciation des méthodes génériques à la traduction (type du receveur connu seulement là) : le parseur reste vivant pour la traduction.

## Chantier Option/Result (décisions 2026-12-10)
- Lib + aide du langage : `lib/option.thrt` (un seul fichier, `addin "option"`) avec `option::Option[T]` et `result::Result[T,E]` (structs génériques).
- Construction par fonctions génériques : `5 option::some[int]`, `option::none[int]`, `5 result::ok[int,E]`, `e result::err[int,E]` (struct à plat).
- Mot du langage `try` : sur none/err la fonction rend tout de suite none/err (err garde son erreur), les defer s'exécutent ; sinon déballe. STRICT : la fonction rend exactement un résultat de la même sorte (Option[U] pour Option, Result[U,E] même E pour Result), sinon erreur.
- Mot du langage `unwrap` (pas une méthode : il doit connaître l'endroit de l'appel) : sur none/err, le compilateur appelle une fonction de la lib avec l'endroit → `fichier:ligne:col: unwrap on a none` sur stderr, code 101. Linux seulement comme mem.
- Méthodes de la lib : `:is_some`/`:is_none`/`:is_ok`/`:is_err` (bool), `:or` (`0 x :or`), `:error` (erreur d'un Result, arrête si ok), `:ok` (Result → Option).

## Chantier système de projet (décisions 2026-12-10)
- Fichier `project.thrt` en syntaxe thrust (lexeur + préprocesseur, donc `#if` marche), blocs à mots-clés au premier niveau :
  `project "demo" version "0.1.0" end`, `executable demo main "src/main.thrt" … end`, `static_library …`, `dependency json git "url" tag "v1.0" end` / `path "../x"`.
- Une cible = UN fichier racine (modèle addin actuel) ; `src/` et les dépendances deviennent des dossiers de recherche. Plusieurs cibles nommées ; `thrust build <cible>`.
- Profils : debug par défaut (-O0, vérifs), `--release` (-O3) ; une cible peut changer `optimize`, `unsafe_arrays` ; sorties `build/debug/`, `build/release/`.
- CLI : sous-commandes `compile`/`run` pour un fichier seul, `-c` gardé comme alias ; `init`/`new`, `build`/`run`/`clean`, `test` (plus tard).
- Dépendances : chemins locaux ET git. `addin "shapes/circle"` (nom de la dépendance = premier dossier). Git : clone auto au 1er build dans `build/deps/<nom>` via la commande `git`, commit dans `project.lock`, ensuite hors réseau ; `thrust update` change le verrou. `tag`/`branch`/`commit`.
- Tests : étape à part, conçue plus tard.
- Étapes : P1 sous-commandes compile/run (-c gardé) ; P2 project.thrt + build/run/clean + cibles ; P3 init/new ; P4 deps chemin ; P5 deps git + lock ; P6 tests.
- P7 (demandé 2026-12-10) : le LSP voit qu il est dans un projet (project.thrt en remontant) et en tire parti : dossiers de recherche des cibles, dépendances (chemin + git clonées), options des cibles.
- P2 décisions : réglages de cible = tout ce qu'a la CLI (`main` obligatoire, `entry`, `optimize 2|size|tiny|fast`, `unsafe_arrays`, `define`, `include`, `link`, `platform` (= --target), `output`) ; le bloc `project "demo"` a `version` + réglages communs. `thrust build` = toutes les cibles (ordre du fichier), `build <cible>` une seule. `thrust run [cible] [-- args]` : sans nom, le seul exécutable (erreur avec la liste s'il y en a plusieurs) ; 1er argument en `.thrt` = ancien run fichier. Profil debug = -O0 + vérifs + `-debug` ; `--release` = -O3 sans -debug.
- P3 décisions : `thrust new [lib|exe] <nom>` et `thrust init [lib|exe]` (exe par défaut). main.thrt du modèle = main vide pour l'instant (hello world avec io::print quand la lib standard io existera, chantier ultérieur). `git init` si git existe et pas déjà dans un dépôt, + `.gitignore` avec `build/` ; `--no-git` l'empêche.
- P4 décisions : une dépendance est un projet thrust avec une cible bibliothèque (static/shared) ; `addin "shapes/circle"` cherche dans le dossier du fichier racine de cette lib, `addin "shapes"` seul inclut ce fichier racine. Pas transitif (chacun voit ses propres dépendances, comme cargo). Seuls les `include` de la lib de la dépendance s'appliquent à ses fichiers (define/link/optimize = ceux du projet qui compile).
- P5 décisions : sans tag/branch/commit = branche par défaut (HEAD). `thrust clean` efface tout build/ (deps comprises, reclone au commit du verrou). Verrou périmé (url/ref changée dans project.thrt) = seule cette dépendance re-résolue, verrou réécrit. Dépendances git indirectes clonées dans build/deps de la RACINE, un seul project.lock (racine) ; le lock des dépendances est ignoré. project.lock en syntaxe thrust : `locked <nom> git "url" tag "v1.0" commit "<sha>" end`. `thrust update` = tout, `thrust update <nom>` = une. Même nom avec sources différentes dans le graphe = E1104.
- À TESTER PLUS TARD (demandé 2026-12-10, validation P5) : dépendance passant de `commit "x"` à rien (garde l ancien commit), url avec `"` dans project.lock (pas d échappement), dépôts https/ssh (seul file:// testé). Aussi P4 : `link` d une dépendance non transmis. — VÉRIFIÉ le 2026-12-21 : de `commit "x"` à rien, le commit le plus récent de la branche par défaut est repris sans `update` (voulu par l'utilisateur, déjà testé) ; url avec `"` échappée et relue (déjà testé) ; `link_arg` des dépendances transmis une fois (déjà testé) ; https et http essayés avec THRUST_NETWORK=1 sur github.com/PalsFreniers/thrustlibrepotest (4 révisions chacun, passe) ; ssh retiré du test réseau (choix de l'utilisateur) et devenu une mauvaise pratique : W1101 à la lecture de project.phrt (`ssh://`, `git+ssh://`, `user@host:path`), clone fait quand même, testé hors réseau par un faux ssh (GIT_SSH_COMMAND) ; les avertissements de project.phrt étaient perdus quand la compilation continuait (begin_compilation), affichés maintenant avant ; limite gardée (shortcut dans project_command) : ceux des project.phrt des dépendances ne se voient qu'avec une erreur.
- P6 décisions (2026-12-10) : `test "nom" … end` (nouveau mot), seulement dans les fichiers de `tests/` du projet compilés par `thrust test`, erreur ailleurs. Les fichiers de tests/ voient les dossiers des cibles (dossiers des fichiers racines + `include` de toutes les cibles) + les dépendances ; le `main` d un exécutable n est pas l entrée en test. `assert "message" <code qui laisse un bool> end` (bloc comme static_assert, message obligatoire), erreur hors d un bloc `test` (la lib standard aura ses fonctions d assertion plus tard). Échec : `fichier:ligne: assertion failed: <message>` sur stderr, code 102. Un processus par test ; `thrust test [filtre]` ; une ligne par test (`... ok` / `FAILED` + sa sortie), puis `N passed, M failed`, sortie 1 si échec ; `-s` = échecs + résumé seulement.
- P8 syntaxe des projets (demandé 2026-12-10) : fichier `project.phrt`, verrou `lock.phrt`. Tous les blocs avec `as … end` (`executable demo as main "src/main.thrt" end`, `project "demo" as … end`, `dependency x as path "…" end`, `locked x as … end`). `include` → `addin "dir"`, `link` → `link_arg`. `define NOM <tokens> end` = vraie macro injectée dans le programme compilé (ex. `define SHOUT "loud" puts end`), vide = seulement pour #ifdef. `dependency` garde son nom.

## Reste à faire avant la lib standard (décisions 2026-12-11)
- R4 (en premier) : test/libRepo = petit projet bibliothèque thrust avec son propre git (commit + tag v1), ignoré par le dépôt du compilateur ; l utilisateur le pousse sur GitHub ; puis test réseau optionnel (THRUST_NETWORK=1) en https ET ssh avec ses urls.
- R1 : passer de `commit "x"` à aucune révision RE-RÉSOUT (le verrou note la révision demandée) ; échapper les `"`/`\` des urls dans lock.phrt.
- R2 : les `link_arg` de la lib d une dépendance (et des siennes) sont transmis au projet qui compile ; doublons supprimés ; erreur si la même lib C est demandée en versions différentes (`-l:libssl.so.1` / `.so.3`, chemins explicites, ou `-lfoo` avec des `-L` différents), avec les deux dépendances en cause.
- R3 : deux dépendances par chemin de même nom mais de dossiers différents = E1104 ; `version "<exigence>"` dans un bloc dependency, opérateurs `>=1.2`, `=1.2.3`, `^1.2`, `~1.2`, "1.2" seul = ^1.2 (semver, 0.x à la cargo) ; erreur si le projet de la dépendance n a pas de version ou une version qui ne convient pas.
- R5 : objet `Compilation` (diagnostics, textes des sources, limite d erreurs, point de reprise) créé et libéré à chaque compilation, atteint par un pointeur courant (les appels de fail/report ne changent pas) ; remplace le `shortcut:` de diag.c3.

## Chantier lib standard complète (décisions du 2026-12-11)
- Plateforme : Linux seul (appels système), mais TOUT passe par `std::sys`, prévu pour recevoir d autres OS plus tard.
- Rangement : `lib/std/<module>/<fichier>.thrt` ; `addin "std/io"` (= lib/std/io.thrt, inclut tout io), `addin "std/io/<fichier>"` (un fichier), `addin "std"` (tout).
- mem, option, testing DÉPLACÉS dans std/ (`addin "mem"` ne marche plus) ; compilateur (try/unwrap, thrust test), doc et tests mis à jour.
- Espaces de noms : `std::io::`, `std::mem::`, `std::check::`… (`use std::io` pour raccourcir).
- Modules : sys, io, fmt (texte ↔ nombres), str + String, list (List[T], tri, recherche), map (Map[K,V], Set[T]), fs, os (args, env, exit, horloge), math, check.
- Erreurs du système : `Result[T, std::sys::Error]`, Error = enum tiré de errno.
- io : affichage par MÉTHODE `:print` (le type choisit ; une struct utilisateur a la sienne), avec `:println`, `:eprint`, `:eprintln`.
- Tampon : stdout tamponné, vidé par un NOUVEAU `#pragma atexit <nom> [priorité]` (comme destructor de gcc) : n importe où, fonction `fn -> as` ;
  la plus petite priorité passe en dernier, sans priorité = après celles qui en ont, à égalité ordre inverse de déclaration.
  Appelées à la fin de main ET par os::exit.
- str : octets, + quelques fonctions UTF-8 (compter/parcourir les caractères).
- String/List/Map : tas de mem par défaut, arène au choix à la création (pointeur d allocateur gardé) ; mémoire épuisée en grandissant = arrêt avec message.
- Map/Set : clés hachées par la méthode `:hash` et comparées par `=` (lib fournit :hash pour entiers, bool, str ; struct utilisateur = fn K:hash + operator =).
- Assertions de la lib : `std::check::that` (bool + message), `std::check::equal[T]`… ; échec = message sur stderr, code 102.
- Doc : library.md devient un index, une sous-page `library/<module>` par module (en + fr).
- Helpers à la main (doc/examples/lib/io.thrt, test/programs/lib/std.thrt et sys.thrt) : TOUS remplacés par std/io, sorties revues.
- PLUS TARD (ne pas oublier) : io::format à trous (`"x = {}"`) attend les VARIADIQUES (prévues avec d autres fonctionnalités),
  y compris les variadiques des génériques ; les génériques à paramètres CONSTANTS viendront en même temps :
  syntaxe `[uint N]` (type puis nom, comme les paramètres ; un nom seul = un type), valeur de tout type connu à la compilation. — VÉRIFIÉ le 2026-12-21 : fait par F2 (fmt::format, io::printf à trous, tests format et format_fail) et G3 (paramètres constants `[uint N]`, test generic_constants).
- Questions de détail de chaque module : posées au début de son étape.
- Étapes (un commit chacune, validée par l utilisateur) : C1 `#pragma atexit` (compilateur) ; S0 std/ + sys + déplacement mem/option/testing ;
  S1 io ; S2 fmt ; S3 str/String ; S4 list ; S5 map/set ; S6 fs ; S7 os ; S8 math ; S9 check ;
  S10 intégration (hello world de `thrust new`, helpers remplacés, index de la doc).
- AJOUT (demandé 2026-12-11) : le démarrage (`_start`, comme crt0/crt1 de la libc) passe dans la lib standard, pour TOUTES
  les cibles, afin qu un programme freestanding puisse définir son propre `_start` comme en C. Étape après S0 (besoin de sys) ;
  ses questions (choix du démarrage, option freestanding, cibles sans OS) au début de l étape. C1 garde le _start du compilateur en attendant.
  memset/memcpy/memmove/memcmp (aujourd hui dans std/mem/bytes, shortcut) iront dans cette étape (décision 2026-12-11).
- C1 décisions : `#pragma atexit|atinit <nom> [prio]` n importe où, nom résolu comme un appel à cet endroit (private ok, instance
  explicite `f[int]` ok), prio constante 0..65535 (absente = 65535), ordre gcc (fini à l envers : sans prio d abord, plus petite en dernier,
  égalité = inverse de déclaration). Signature `fn f as` stricte, deux fois = erreur. La fonction `init` par son nom disparaît.
  Enrobage par fonction avec drapeau (une seule exécution). llvm.global_ctors/dtors. _start Linux : init_array, main, thrust::fini, exit.
  `fn thrust::fini as` prédéfinie : ELF = parcourt .fini_array à l envers ; bibliothèques et cibles non ELF = appelle la liste thrust directement.
  Arrêts sur erreur (unwrap 101, assert 102, oom) ne lancent PAS les atexit.

## Chantier asm + std/crt (décisions du 2026-12-11, avant S1)
- C2 `asm` (compilateur), toujours volatile :
  - premier niveau : `asm "ligne" "ligne" … end` = assembleur du module, une chaîne par ligne (pour `_start:`, `.globl`).
  - dans une fonction : `asm int x int n:rax -> int quotient int rest:rdx uses rcx r11 as "…" "…" end` : entrées prises sur la pile,
    résultats rendus, nommés comme des paramètres ; un résultat sans nom = `ret`. `nom:registre` impose le registre, sinon le compilateur choisit.
    Citation dans le texte : `{nom}` (le $ reste à l assembleur). `uses` (CONTEXTUEL, pas réservé, décision 2026-12-11) + registres en mots nus ; mémoire et drapeaux écrasés D OFFICE.
  - syntaxe : celle de nasm par défaut = Intel sans préfixes sur x86 (inteldialect, `.intel_syntax noprefix` pour le module) ; aarch64/riscv : la seule syntaxe.
- C3 std/crt :
  - `addin "std/crt"` ajouté AUTOMATIQUEMENT à tout exécutable (comme crt1.o) ; `--freestanding` (CLI + réglage `freestanding` dans project.phrt)
    l empêche, le programme définit alors son `_start` (`#pragma export "_start"` ou asm). Cibles sans OS (elf-*, mcu, wasm) : freestanding implicite.
  - Linux : `_start` écrit dans std/crt avec asm (par architecture) ; réserve (argc + envc) × sizeof str sur sa pile pour les vues.
  - Cibles avec libc (macOS, BSD, Windows, Android) : std/crt exporte la fonction C `main(argc, argv)`. Le compilateur ne génère plus de point d entrée.
  - Noms prédéfinis par le compilateur : `thrust::main` (fonction d entrée, -e / #pragma entry), `thrust::argv`, `thrust::envp`,
    `thrust::init` et `thrust::fini` (parcours des tables). La lib les appelle/remplit.
  - `#c` SUPPRIMÉ ; `#v` = arguments et `#e` = environnement, de type `array str` (longueurs calculées au démarrage).
  - memset/memcpy/memmove/memcmp passent de std/mem/bytes à std/crt.
  - Réponses finales : `#c` → erreur dédiée E0317 (« `#c` was removed », aide `#v.len`) ; `#v`/`#e` dans une bibliothèque = ceux du programme
    (globales externes thrust.argv/thrust.envp) ; `#v` contient argv[0] comme en C.
  - Fait : `_start` asm → `thrust_crt_size` (taille des vues) → réserve sur la pile → `thrust_crt_start` (remplit, init, main, fini, exit).
    Libc : `main` C via malloc. `strlen` ajouté dans std/crt/memory (LLVM -O2 change la boucle de longueur en strlen).
    Tests : parse_text et ir_of compilent sans crt (freestanding), `ir_of(..., crt: true)` pour les tests du démarrage.

## Décisions 2026-12-11 (après C3)
- C3b `#v`/`#e` dans une bibliothèque liée à un programme C (aujourd hui : référence indéfinie à thrust.argv) : « Faible + constructeur » :
  la lib DÉFINIT thrust.argv/envp en weak (vides) ; std/crt ajoute aux libs une fonction de .init_array qui, si vides, les remplit avec
  argc/argv/envp passés par glibc/macOS/FreeBSD (prototype C vérifié : lien et dlopen). Vides sur musl et Windows (pas de repli).
- S1 std::io :
  - tampon stdout « comme la libc » : par ligne si terminal (ioctl TCGETS), sinon quand plein ; stderr sans tampon ; 4 KiB ; vidé par atexit et io::flush.
  - méthodes :print :println :eprint :eprintln sur entiers (décimal, uint8 = nombre), bool (true/false), str, ptr (0x… hexa, null → `(null)`).
  - erreurs : print ne rend rien et garde la première erreur ; io::flush rend Result[bool, sys::Error].
  - type io::Writer (fd + tampon + première erreur), stdout global, réutilisé par fs (S6).
  - lecture : io::read (array uint8 -> Result[uint,Error]) et io::read_line dans un tampon donné ; le \n est GARDÉ (0 = fin), ligne trop longue :
    rend ce qui tient, la suite à l appel suivant (comme fgets). Version String en S3.
  - méthodes sur types natifs déclarées dans std::io : trouvées sans `use` (vérifié).
- S2 std::fmt (décisions 2026-12-11) :
  - texte dans un tampon donné (array uint8) → rend la str écrite ; trop petit = TRONQUÉ (comme snprintf), sans erreur.
  - options : base 2..16 (minuscules, fmt::upper), largeur + remplissage (octet) + alignement gauche/droite/centre (impair : le surplus à DROITE),
    signe + (fmt::plus), préfixe 0b/0o/0x seulement pour 2/8/16 (fmt::prefix), fmt::zeros = zéros après signe et préfixe (fill '0' seul remplit devant tout).
  - forme : struct fmt::Spec rempli par des fonctions qui le prennent en premier : `fmt::spec 16 fmt::base 8 fmt::width`, puis `255 spec text fmt::int`.
  - noms : fmt::int (int64), fmt::uint (uint64), fmt::float (float64), fmt::str, fmt::bool, fmt::ptr.
  - flottants dès S2 : :print avec 6 décimales (%f) ; fmt avec précision ; EXACT comme printf (grands entiers) ; -0.000000 garde le signe,
    inf/-inf/nan (majuscules avec upper), largeur oui, zeros non.
  - fmt::str : la précision limite le nombre d OCTETS (%.3s).
- S3 str/String (décisions 2026-12-11) :
  - fonctions dans le namespace std::str, ordre naturel (`text "b" str::find`) ; familles : recherche (find/rfind → Option[uint], contains,
    starts_with, ends_with, count), découpe (slice : bornes hors chaîne = ARRÊT du programme ; split/lines = itérateur str::Split, `:next` → Option[str] ;
    trim/trim_start/trim_end), comparaison (compare -1/0/1, equal, ordre insensible à la casse ASCII), conversion (parse_int/parse_uint/parse_float).
  - parse : Result[T, str::ParseError] enum EMPTY / INVALID_DIGIT / OVERFLOW (pas de position) ; base 2..16 ; signe + et - (- toujours refusé par
    parse_uint, même -0) ; espaces autour ignorés ; préfixe 0x/0o/0b accepté s il correspond à la base ; `_` seulement ENTRE deux chiffres (aussi dans float).
  - parse_float : syntaxe décimale de strtod (1.5, .5, 5., -2e10, inf/infinity/nan casse ignorée, pas d hexa), EXACT (le plus proche, comme strtod).
  - String : std::str::String, ptr Arena (null = tas), str::new / str::new_in, capacité doublée, mémoire épuisée = arrêt avec message ;
    méthodes :append :view :free :push (octet) :push_char (UTF-8) :clear :reserve :insert :remove :truncate :pop (Option[uint8]).
  - UTF-8 : std::str::utf8 : decode (point de code + longueur ; invalide = U+FFFD et avance d UN octet), count, valid ; String:push_char.
  - io::read_line_to : ajoute toute la ligne (\n compris) à une String qui grandit ; Result[uint, sys::Error], 0 à la fin.
- S4 list (décisions 2026-12-11) : std::list::List[T] (addin "std/list"), mémoire comme String (list::new[T] tas, list::new_in[T] pool arène,
  capacité doublée, arrêt si refusée) ; :get arrête hors bornes + :try_get → Option[T] ; méthodes : push/pop, get/set, view (array T),
  insert/remove (indice, rend T) + remove_range (intervalle), clear/reserve/truncate, extend (array T), reverse, swap, sort_by (STABLE, fusion,
  fonction `fn T T -> bool end` vrai quand a vient avant b ; pas de :sort avec <), find → Option[ptr T] (égalité `=`), contains → bool.
- S5 map/set (décisions 2026-12-11) : ordre d insertion ; retrait = la DERNIÈRE entrée prend la place (O(1), sans trous, l ordre change) ;
  SipHash avec graine, graine = getrandom au premier hachage, sinon horloge + adresse de pile ; :hash avec un Hasher
  (`fn K:hash ptr hash::Hasher h K self`, comme Rust) ; clés str COPIÉES dans la mémoire de la map ; Set[T] avec opérations d ensemble ;
  noms insert / get / remove (insert rend l ancienne valeur en Option[V]).
- S6 fs (décisions 2026-12-20) :
  - familles : fichier entier (dans une String), dossiers (créer avec parents, retirer, parcourir), gestion (supprimer, renommer, copier, existe, stat), chemins (fs::path).
  - ouverture par réglages comme fmt : fs::options (rien par défaut ; sans lecture ni écriture = INVALID_ARGUMENT) + fs::reading/writing/creating/
    truncating/appending, et trois réglages tout faits fs::to_read, fs::to_write (crée et vide), fs::to_append (crée et ajoute) ; `path fs::to_read fs::open`.
  - fs::File = descripteur brut, SANS tampon ; tampons à part : io::Writer (existe) et nouveau io::Reader public (:init :read :read_line :read_line_to) ;
    l entrée standard devient le global io::stdin de ce type, io::read/read_line/read_line_to restent.
  - chemins C : copiés sur le TAS, rendus après l appel.
  - dossier : itérateur `:next` → fs::Entry (nom str valable jusqu au prochain :next, type), sans . ni .., ordre du système.
  - fs::remove, fs::remove_dir (vide), fs::remove_all (récursif, sans suivre les liens).
  - fs::copy écrase la cible et garde les droits de la source ; fs::stat suit les liens, fs::link_stat non ; fs::exists → Result[bool,Error].
  - fs::path::join ajoute à une str::String, sans doubler le / ; un nom absolu remplace tout.
  - S6 en trois commits : S6a io::Reader ; S6b fichiers (File, réglages, read_file/write_file/append_file, remove, rename, copy, exists, stat) ; S6c dossiers + fs::path.
  - choix validés : copy sur soi-même = INVALID_ARGUMENT ; droits 0666/0777 & umask ; O_CLOEXEC ; EINTR relancé sauf :close ; mémoire refusée pour un
    chemin = erreur OUT_OF_MEMORY ; create_dirs réussit si le dossier existe, create_dir = ALREADY_EXISTS ; path : .bashrc sans extension, / final ignoré,
    / sans parent ni nom ; stat par statx (Linux 4.11) ; Dir:next → Result[Option[Entry],Error]. Pas de seek, chmod, liens.
- S7 os + time (décisions 2026-12-20) :
  - familles : os::exit, environnement (lire ET changer : env/set_env/unset_env, #e change aussi), dossier courant, pid, aléatoire, aide aux arguments, lancer un programme, temps.
  - temps : type time::Duration (int64 ns, opérateurs + - <…), time::Instant (monotone), dates UTC ; ISO 8601 écrit (2026-12-20T18:50:03Z) et lu
    (fractions et décalage +01:00 ramené à UTC) ; pas de fuseaux ; dépassement de durée = ARRÊT code 101.
  - arguments : itérateur os::Args `:next` (option courte / longue / argument simple), `:value` ; accepte --name=value, -abc groupées et -ofile, -- termine. Pas d aide auto.
  - programme : type os::Command (os::command, :arg, réglages, :run / :spawn) ; entrées/sorties héritées, capture stdout/stderr dans des String ; pas de tubes ni
    fichiers ; nom sans / cherché dans PATH ; fin = struct os::Status (code, signal, :success).
  - S7 en quatre commits : S7a std/time ; S7b os de base ; S7c os::Args ; S7d os::Command. Choix validés : parse refuse sans fuseau, dates impossibles et
    seconde 60 ; années 0–9999 ; time::Time = secondes + ns séparées ; sleep reprend après signal, durée négative = rien ; os::env = vue jusqu au prochain
    changement, nom invalide = INVALID_ARGUMENT ; valeur d option absente = none ; programme introuvable = erreur NOT_FOUND de :run/:spawn ; enfant reçoit l env modifié.
- S8 math (décisions 2026-12-20, plan validé : S8a compilateur ; S8b entiers et bits ; S8c flottants de base et Random ; S8d transcendantes ; choix 1 à 7 du plan) :
  - familles : entiers, bits, flottants de base, transcendantes (< 1 ulp, type fdlibm/musl, même résultat sur les 5 architectures), hasard avec graine
    (math::Random : intervalle sans biais, flottant 0–1, mélange). Dépassement entier = Option. float64 seulement.
  - compléments : checked_add/sub/mul, sinh cosh tanh + inverses + cbrt, expm1 log1p, clamp, degrés/radians, interpolation.
  - compilateur : riscv32 passe de rvimac à `--riscv-cpu=rvgc` (sinon __muldf3 introuvable) ; x86 passe à SSE2 par l'attribut
    "target-features"="+sse2" sur chaque `define` de l'IR (les options de c3c --cpu-flags/--x86cpu/--x86vec n'ont aucun effet sur un .ll). Les deux essayés :
    résultat bit pour bit égal à x64. asm refuse les flottants : sqrt passe par l'adresse. Référence de calcul : mpmath (python3 -I).
- Étape à faire juste APRÈS S8 (validé 2026-12-20) : limite E0305, les noms internes (paramètres, let) d un générique de la lib ne doivent plus se heurter aux fonctions du programme (ex. fn next ou fn before dans le programme). → Fait : liaisons qui cachent les noms extérieurs (sauf macros), avertissement W0301 hors de la lib standard.
- S9 décisions (2026-12-20) : std::check partout, toujours actif (debug et release), code 102 ; place donnée par `#pragma caller_place` (dernier paramètre `str` écrit, rempli par le compilateur, pas d adresse) ; message obligatoire sur toutes les vérifications ; near = tolérance absolue ; `#pragma noreturn` (check::fail, os::exit…) ; `=`/`!=` sur str définis dans std/str (pas sur bool : `^ !`).

## Variadiques (décidé le 2026-12-20)
- va_list : type intégré (une cellule), paramètre placé n'importe où ; valeur thrust qui garde les types (pas l'ABI C). Un extern écrit en thrust prend un va_list tel quel.
- Construction : `va_init … end` ; les cellules au-dessus de la hauteur du début forment les valeurs ; le bloc PEUT consommer en dessous. Une struct (ou str) = UNE valeur. Mémoire dans le cadre de la fonction (comme C), pas rendable.
- Lecture par indice vérifiée, méthodes INTÉGRÉES (sans addin) : :len, :type (typeid), :type_name, :get[T] (101 + place si mauvais type), :is[T] (bool) ; pas de sucre istype.
- typeid T : uint64 = hachage du nom complet (stable entre compilations) ; alias = même typeid, type = autre.
- Cva_list (V2) : mot-clé `va_rebind` (va_list → Cva_list, mémoire dans la fonction), tous types selon l'ABI C ; opaque (thrust ne le lit pas) ; pas d'extern C à `...` (passer par vprintf…). Doc : Cva_list seulement pour les fonctions hors du langage.
- flatout : pas maintenant (une struct est déjà ses cellules).
- Découpage : V1 (va_list, va_init, typeid, méthodes, messages) puis V2 (Cva_list, va_rebind, 5 cibles, testé contre du C compilé par clang 19).
- PLUS TARD (trouvé en vérifiant V1, pas lié aux variadiques) : un programme et une bibliothèque thrust compilée à part qui incluent tous deux std/io ne se lient pas (symboles en double : int:print…). Cause : lower.c3 met `weak` aux fonctions `std::…` d une bibliothèque, mais pas aux méthodes de la lib (`int:print`). Et une bibliothèque n'a pas std/crt/bounds : un indice hors bornes ou un mauvais :get y finit en trap, sans message. — VÉRIFIÉ le 2026-12-21 : corrigé aux petits correctifs (lib standard weak d'après le fichier, méthodes comprises ; std/crt/library inclut std/crt/bounds), test libraries_share_the_standard_library_with_the_program.
- V2 (décidé le 2026-12-21) : va_rebind permis sur les cibles de même ABI que les 5 Linux (Linux, BSD, Android, elf-*, mcu-x86, macos-x64, ios-x64-sim), erreur ailleurs ; la zone C est remplie à va_rebind seulement (boucle dans std/crt), va_init ne fait que réserver la place.
- PLUS TARD : le serveur de langage émet W0301 dans les fichiers de la lib standard (vu avec build/lib dans les tests LSP), alors que la compilation ne le fait pas : vérifier library_paths dans lsp.c3. — VÉRIFIÉ le 2026-12-21 : en vrai, main remplit editor_library ; c'était le serveur des tests qui n'en avait pas (lsp_child le remplit maintenant), test lsp_knows_the_standard_library_through_a_link.

## format et models (décidé le 2026-12-21)
- format : fmt::format (modèle, va_list, tampon -> str coupé) + io::printf / io::eprintf ; trous Python/Rust `{}`, `{1}`, `{:spec}` = [remplissage][<^>][+][#][0][largeur][.précision][b|o|x|X|c|e|E], `{{` `}}` ; mélange numérotés / dans l'ordre comme Rust ; chaque valeur doit servir ; erreurs → arrêt 101 avec la place ; str/bool/caractères à gauche, nombres à droite ; flottant dans `{}` = le plus court exact, forme Python (puissance si exposant < -4 ou >= 16, `1.0`) ; `{:e}` le plus court en puissance (`2.5e+00`), `{:.3e}`.
- Écriture d'une valeur : méthode `:format` par type (`fn Point:format ptr fmt::Formatter f ptr Point self`), défauts pour les types de base dans la lib ; AUCUN repli (enum, type, ptr T sans :format → refusé).
- La méthode se retrouve par un MODEL (premier pas vers les traits), syntaxe PROVISOIRE (à revoir ensemble plus tard) :
  `model <Nom> has <signatures sans self> end` ; le receveur est TOUJOURS `ptr Self` (un type qui satisfait doit avoir `ptr T self`).
  `struct <nom> is <Model> and <Autre> … end` : explicite, vérifié À LA FIN DU PROGRAMME ; sans `is`, un type qui a les méthodes se convertit quand même (comme Go/C3). `is` permis sur struct, union, enum, type, génériques ou non.
- Valeur de model : deux cellules (table, adresse) ; table = typeid, nom, méthodes ; origine : `i args :as[M]` (Option) et `ptr T @M` (vérifié à la compilation).
- Ordre : étape models d'abord (commit), puis format.
- Fait (étape models) : seul `model` est un mot-clé ; `has`, `is`, `and` sont lus selon leur place (pas réservés : `fn has` de test/programs/enums.thrt reste valide) ; `Self` pas ajouté (inutile, le receveur est implicite). Model = struct (table, adresse), table = typeid, str du nom, méthodes. `:as[M]` = switch sur les typeid des types du programme qui satisfont (instances génériques comprises).
- Limites (shortcut:) : une méthode private satisfait partout ; `:as` ne connaît pas les types d'une bibliothèque compilée à part ; pas de conversion model → model.
- PLUS TARD (non vérifié à l'étape models, 2026-12-21) : (1) méthode `private` qui satisfait un model hors de son namespace (idée : ne compter que les méthodes visibles depuis la conversion / la déclaration du type) ; (2) `:as` dans une bibliothèque compilée à part ne voit pas les types du programme (idée : tables exportées en symboles faibles `thrust.model.<M>.<typeid>` cherchées à l'édition de liens) ; (3) conversion model → model (idée : `:as[M]` sur une valeur de model, via son typeid, comme pour un va_list) ; (4) un model vide fait une table par type du programme (idée : pour un model vide, une seule table par type, partagée, ou n'émettre que les types vus dans un va_init) ; (5) models dans les sessions LSP (survol `model`, complétion de `:as[`) non testés. — VÉRIFIÉ le 2026-12-21 : (1) corrigé, une méthode private ne satisfait un model que dans son namespace (E0319/E0318, `:as` none) ; (2) confirmé par essai, `none` comme documenté ; (3) déjà fait aux traits, testé (traits.thrt) ; (4) corrigé, model sans méthodes ni ancêtres : l'entrée du va_list ou la table source sert de table (un mot nul ajouté en tête des tables), 0 table et 0 switch ; (5) session test/lsp/models, survol et complétion de `:méthode` ajoutés pour tous les types. En passant : régression du retrait des fonctions trouvée et corrigée (bibliothèque : fonctions private de la lib standard internes, sinon son tampon n'était pas vidé).
- format (2026-12-21) : les valeurs EN TROP dans un va_list sont IGNORÉES (pas d'erreur) ; les autres erreurs arrêtent en 101.
- PLUS TARD (F1, non vérifié) : la comparaison de masse à Python (scratchpad ryu/mass.py) n'est pas dans la suite ; fmt::scientific avec précision : au plus 1399 chiffres, 1,4 Ko de pile, lent pour les tout petits nombres (idée : n'écrire que les décimales utiles en calculant d'abord l'exposant). — VÉRIFIÉ le 2026-12-21 : 3 × 3000 flottants tirés par leurs bits + cas limites, comparés à Python (repr, e court, %.Ne, %.Nf, précisions jusqu'à 1000) : 0 différence ; test/programs/float_mass (250 valeurs + 5e-324 à 1000 décimales, attendu de Python, PORTABLE). scientific avec précision ne demande plus que les décimales exactes (position du dernier bit à 1, au moins 1) : 1.5 de 208 à 7,8 µs ; 5e-324 reste ≈ 860 µs (shortcut dans ryu.thrt). En passant : régression du retrait des fonctions corrigée (tableau `wanted` des tables non mis à zéro, talloc_array → temp_array).
- PLUS TARD (F2, non vérifié, 2026-12-21) : (1) la suite est passée de 562 à 832 s (format_fail compile 55 programmes ; std/io inclut maintenant fmt/format + Ryu) : mesurer le temps de compilation et la taille d'un programme simple, idée : ne pas inclure format/Ryu depuis std/io mais seulement depuis io/printf à la demande ; (2) shortcut: flottant avec précision > ~1000 décimales coupé (tampon 1400), messages d'erreur ≤ 200 octets ; (3) le compilateur accepte deux `#pragma noreturn` de suite sans rien dire (à refuser, E0117 ?). — VÉRIFIÉ le 2026-12-21 : (1) std/io sans Ryu/format, mesuré (hello 131 Ko -O0) → les fonctions inutilisées ne sont jamais retirées, étape à part prévue (internal + `#pragma keep <name>`) ; (2) au-delà de 1000 décimales : arrêt 101, message coupé finit par `...` ; (3) W0106.
- PLUS TARD (traits, non vérifié, 2026-12-21) : (1) la recherche `:as[M]` ne donne les corps d'un model qu'à un type qui a au moins une de ses méthodes (sinon un model tout en corps serait satisfait par int, ptr…) : idée, ne donner les corps qu'aux types qui disent `is M` dans `:as` et le documenter ; (2) pas de test : méthode par défaut instanciée pendant la compilation d'une bibliothèque, traits dans les sessions LSP (survol de `Self`, des contraintes), méthode privée qui satisfait un model (déjà noté) ; (3) les contraintes ne sont pas vérifiées dans le corps du générique (choix de l'utilisateur), un appel à une méthode hors du model compile donc pour les types qui l'ont. — VÉRIFIÉ le 2026-12-21 : (1) choix de l'utilisateur, `:as[M]` ne donne les corps qu'aux types qui disent `is M` (Parser.claimed, Method.from_body : un corps fait par `@M` ou `T is M` ne compte pas pour `:as`, sans dépendre de l'ordre), testé (traits.thrt, Half), doc en/fr ; (2) test libraries_make_the_bodies_of_their_models, session LSP traits (survol de `Self` corrigé : « the type that satisfies the model », il donnait « 0 methods »), private déjà réglé aux models ; (3) documenté en/fr (models.md).
- PLUS TARD (petits correctifs, non vérifié, 2026-12-21) : (1) pas de test propre à in_library en chemins absolus (W0301 du LSP dans la lib) : idée, un fichier de test/projects/lib avec une liaison qui masque un nom, ouvert par une session LSP ; (2) canonical_path ne suit pas les liens symboliques : une lib installée par lien n'est pas reconnue (idée : realpath des deux côtés) ; (3) changement d'API : io::printf demande maintenant `addin "std/io/printf"` (à signaler dans des notes de version s'il y en a). — VÉRIFIÉ le 2026-12-21 : (1) session LSP library (fichier de la lib par son chemin et par un lien : pas de W0301 ; fichier hors lib : W0301) ; au passage, le serveur LSP des tests n'avait aucun dossier de lib (editor_library vide, lsp_child le remplit comme main) ; (2) choix de l'utilisateur, canonical_path suit les liens partout (realpath, chemin absolu si le fichier n'existe pas ; vérifié : le test échoue sans) ; limite gardée (shortcut dans preprocessor.c3) : un fichier pas encore écrit dans un dossier atteint par un lien garde le chemin du lien ; (3) choix de l'utilisateur, CHANGELOG.md à la racine.
- PLUS TARD (G3, non vérifié, 2026-12-21) : (1) `Parser.joined` (mots relus jusqu'au `]`) n'est branché qu'à l'entrée de `word` et `type_named` : pas de test pour `ptr Buffer[int, 4]`, un argument de fonction `Buffer[int, 4]` ou une signature de pointeur de fonction ; idée, un test par position de type, et brancher `joined` dans le lecteur de types commun s'il en manque ; (2) l'erreur sur une valeur constante pointe tout le mot `Buffer[…]` : idée, garder la position du morceau dans `parameter_pieces` et la passer à `constant_argument` ; (3) pas de test LSP (survol de `N`, instance `Buffer[int, 4]` dans une session). — VÉRIFIÉ le 2026-12-21 (étape des éléments de tableau) : (1) testé, marche ; (2) corrigé ; (3) session LSP packs.
- PLUS TARD (G4, non vérifié, 2026-12-21) — à vérifier à l'étape suivante (demande de l'utilisateur) : (1) `defer` dans le corps d'un `each` (rejoué après la marque qui délie `T`) : idée, un test, et si faux faire porter la liaison de `T` aux mots rejoués ; (2) serveur de langage sur les paquets (survol de `T`, de `values`, complétion) : idée, une session LSP de test ; (3) `,U.membre` refusé sur toute union (operators.c3, `!type.is_struct`), antérieur à G4. — VÉRIFIÉ le 2026-12-21 : (1) marche, testé ; (2) trois trous corrigés, session LSP packs ; (3) corrigé, unions acceptées.
- PLUS TARD (limites gardées, 2026-12-21, à régler avec l'utilisateur) : (1) LSP, la complétion après `:` propose les méthodes de tous les types, pas celles du type sur la pile (idée : vérifier la pile jusqu'au curseur et filtrer ; `shortcut:` dans src/lsp.c3 complete) — RÉGLÉ le 2026-12-21 : le type du receveur est relevé à la traduction (call_method, sur le mot du curseur ; un `:` seul devient un appel sans nom pendant la complétion), seules les méthodes qui marchent sont proposées (même receveur valeur/ptr, instances d'un générique, model, va_list), toutes si le type est inconnu (choix de l'utilisateur) ; session LSP stack_completion ; (2) test/support.c3 `execute` lit les sorties après `join` : une sortie de plus de 64 Kio bloque le test sans fin (vu avec une session LSP qui complète tous les noms, et avec une compilation à 250 erreurs sur une cible 32 bits : la suite entière se bloque jusqu'au timeout ; idée : lire pendant que le programme tourne, ou passer par un fichier ; `shortcut:` dans execute). — RÉGLÉ le 2026-12-22 : execute lie stdout et stderr à des fichiers build/test/execute.<pid>.<n>.out/.err, lus en entier après join puis supprimés un par un ; plus de limite de taille ; test long_outputs_are_read_whole (200 000 + 100 000 octets).

## operator at et opérateurs génériques (décidé le 2026-12-22)
- `operator at <type> <conteneur> <type> <indice> … -> <type> … as … end`, appelé par `at <conteneur> <indice> … end` : résultat LIBRE (une valeur ou plus),
  UN OU PLUSIEURS indices de tout type, `strict` accepté et sans effet. `items`/`range`/`view`/`.*` restent aux tableaux.
- Le conteneur a exactement le type du paramètre ; les indices se convertissent comme les arguments d'une fonction (sinon `at l 3 end` ne prendrait pas un `uint`) ;
  types exacts d'abord, plusieurs conversions possibles = E0513. Sur `array T`/`str`, seul l'indice entier est réservé (E0706).
- Étapes : A1 `at` non générique ; A2 opérateurs génériques, TOUS (type retrouvé d'après la pile, comme les méthodes) : syntaxe `operator[T] at …`, le concret passe avant le générique, un opérateur dont les opérandes sont seulement `T` est refusé, pas de paquet `T...` ;
  A3 lib standard : `at` sur List (`ptr T`, arrêt hors de la liste) et Map (`ptr V`, arrêt si la clé est absente).
- PLUS TARD (décision de l'utilisateur, 2026-12-22) : le `at` des tableaux ne regarde que les dernières cellules, donc `at s 0 end` sur une struct sans `operator at`
  qui finit par un entier puis un `ptr T` passe pour un tableau, sans erreur. RÉGLÉ avec le refactor des cellules (2026-12-22) : `at` veut un `array T` ou une `str` (E0516), test at_struct.

## Refactor des cellules (décidé le 2026-12-22)
- Une cellule = UNE valeur d'un type, structs comprises (`str`, `array T`, `alloc` de plusieurs éléments, models, Option…). `dup`, `<>`, `_` agissent sur la valeur entière.
- `v flatout` : pousse les membres, UN niveau (un membre struct = une cellule) ; les éléments d'un membre tableau un par un. Inverse : `x y @Vec`, `n p @str`, `n p @array(int)`.
- Regroupement AUTOMATIQUE seulement à `let`, `peek`, `end` et `ret` (d'après le type écrit), un niveau aussi. Partout ailleurs (arguments, `.`, opérateurs, receveurs, `at`) : cast obligatoire,
  l'erreur le propose.
- Unions : inchangées, elles se forment seules à partir de la valeur d'un membre (une cellule).
- Conséquences choisies à la réalisation (à dire à l'utilisateur) : `fn Vec -> int end` ≠ `fn int int -> int end` ; E0415 retiré (va_init ne peut plus couper une struct) ;
  E0419 `flatout` sur autre chose, un model compris (ses deux adresses ne sont pas des membres) ; E0420 struct donnée à `.8`…`.64` ou `call*` ; `@Speed` direct depuis la struct source d'un `type`.
- Forme interne : Cell.parts = les feuilles, dans l'ordre de Symbol.members ; l'IR et l'ABI restent aplatis comme avant.
