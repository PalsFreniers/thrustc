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
   (die() reste `[ERROR] message` sans bilan : à revoir à l’étape 3, ex. missing_main)
2. Reprise sur plusieurs erreurs + --error-limit + tri par position  ← fait, commité
   Décisions : limite atteinte → `[NOTE] too many errors, stopping now (use --error-limit to raise the limit of N)`
   sans position, non compté ; `--error-limit 0` = pas de limite ; ~5 nouveaux tests multi-erreurs ;
   montrer à l'utilisateur les .err qui gagnent une erreur après le bless.
3. Texte des messages + aide au développeur « à la Rust »  ← en cours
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
   Plan : 3a = G1–G5 + [HELP] + bilan rustc (fait, commité) ; 3b = codes + --explain + pages doc + lot E01 ; 3c… = les autres catégories.
   Suggestions : distance de Damerau (une interversion = 1), au plus 2, moins pour les mots courts, jamais autant que de lettres.
Puis : --lsp.
- Doc du format des erreurs (format, couleurs, NO_COLOR, bilan, --error-limit) : à faire en en+fr dans cli.md À LA FIN du chantier.

## Comment marche la reprise (étape 2)
- `recovery` (JmpBuf*, diag.c3) : `abort_compilation()` y fait un longjmp, ou exit s'il est null.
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
