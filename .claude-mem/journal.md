# Journal

## 2026-12-10
- Analyse initiale du projet, création de .claude-mem/. Build OK, 342/342 tests passent. Aucune modification du code.
- Étape 1 du chantier diagnostics : diag.c3 réécrit (Diagnostic, Severity, extrait, couleurs, bilan), Loc.len, 135 .err régénérés. 342/342. Commité après validation.
- Étape 2 : reprise multi-erreurs (setjmp/longjmp, Parser.depth), --error-limit, 5 nouveaux tests (347/347). Tri par position ajouté. Commité.
- Étape 3a : G1–G5, [HELP], bilan rustc, suggestions (Damerau), 350/350, 141 .err régénérés. Commité.
- Lot 3b : codes (enum Code), --explain, pages Errors en/fr + sous-page preprocessor, 26 codes E01/W01 avec conseils, test/explain.c3 ; bonus : dépassement 64 bits → E0104 (avant : unknown word), W0103 aussi pour fn. 356/356.
- Ajout de la ligne « For more information… try `thrust --explain …` » après le bilan (demandé par l'utilisateur). Lot 3b commité.
- Lot E02 (syntaxe et blocs) : 14 codes E0201–E0214, page syntax.md en/fr, helpers Parser.misplaced/function_only/stray_go/stray_branch/bad_signature/expect_as ; article() ignore un backtick initial. Commité.
- Lot E03 (définitions et noms) : E0301–E0310, page names.md en/fr ; tous les « expected `end` at the end of … » (macro, struct, union, enum, alloc, type de fonction, expr de compilation) réutilisent E0201 via unclosed_definition() ; fr : « binding » (pas « liaison »), comme la doc. Les 4 « … is not available here » de lower.c3 semblent internes (non déclenchables) : à traiter au dernier lot. Commité.
- Lot E04 (pile et types) : E0401–E0409, page stack.md en/fr ; tous les « not enough arguments » (y compris membres, funcall, `.`) → E0401 via missing_values() ; casts → E0407 via bad_cast() ; cast_syntax() pour `@ptr(T)` ; types des opérandes séparés « `a` and `b` » ; bug : unknown_type affichait `@float` au lieu de `float` dans un cast. Commité.
- Lot E05 (mémoire et agrégats) : E0501–E0517 + W0501, page memory.md en/fr ; exemples peuvent demander --unsafe-arrays par une 1re ligne « // thrust --unsafe-arrays » (test/explain.c3 + check_examples.py) ; bug corrigé : struct qui se contient elle-même acceptée si ce n'est pas le 1er membre (taille gardée à 0 jusqu'au end) + test. Commité.
- Lot E06 (enums) : E0601–E0608 + W0601, page enums.md en/fr ; E0608 suggère l'énumérateur le plus proche. Commité.
- Lot E07 (opérateurs et pointeurs de fonction) : E0701–E0709, page operators.md en/fr ; recover() reprend maintenant à la déclaration suivante une fois les blocs fermés (avant : avalait seulement les end orphelins → cascade E0205 après un type de fonction invalide). Commité.
- Lot E08 (compilation) : E0801–E0809 + W0801, page compile-time.md en/fr ; "must leave exactly one value" → E0801 ; message offset reformulé « the step of `offset` must be an `int` but it is … ». Commité.
- Lot E09 (programme et cibles) : E0901–E0904, page program.md en/fr ; 1re ligne « // thrust <options> » des exemples accepte --unsafe-arrays et --target <cible> ; liens [Definitions](definitions) renommés d'après le vrai titre de la page. Commité.
- Nettoyage final des codes : NONE supprimé, internal_error() pour les 4 vérifications internes de lower.c3. 357/357. Reste du chantier : doc du format dans cli.md en+fr, puis --lsp.
- Doc du format des erreurs : section « Errors and warnings » / « Erreurs et warnings » dans cli.md en+fr (exemple vérifié contre une vraie sortie), --error-limit et --explain dans les options globales ; « Lire un diagnostic » de errors.md remplacé par un lien. Commité. Étape 3 du chantier terminée → --lsp.
