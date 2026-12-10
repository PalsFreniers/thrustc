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
2. Reprise sur plusieurs erreurs + --error-limit
3. Texte des messages (liste à faire valider)
Puis : --lsp.
- Doc du format des erreurs (format, couleurs, NO_COLOR, bilan, --error-limit) : à faire en en+fr dans cli.md À LA FIN du chantier.
