# thrust

thrust est un langage compilé, typé statiquement et à pile, de la famille de Forth et de Porth. Un programme est une suite de mots séparés par des espaces : les valeurs sont empilées, et les mots prennent leurs arguments sur la pile puis y poussent leurs résultats. Le compilateur vérifie le type de chaque cellule de la pile, puis produit du LLVM IR et un exécutable natif.

@example first_program

## Ce que thrust apporte

- **Une pile typée** : entiers de largeur fixe, flottants, booléens, pointeurs typés, chaînes, structs, unions, tableaux, enums et pointeurs de fonction, avec des conversions vérifiées.
- **Aucun runtime** : les programmes sont autonomes, la bibliothèque C n'est jamais liée sauf si vous le demandez.
- **De nombreuses cibles** : Linux, les BSD, macOS, Windows, WebAssembly et le bare metal, grâce à LLVM.
- **Une évaluation à la compilation** : constantes, `static_assert`, un préprocesseur et des requêtes de type.
- **Des opérateurs définis par le programme**, y compris la façon dont les valeurs sont lues et écrites à travers les pointeurs.

## Lire cette documentation

La page [Démarrage](getting-started) installe le compilateur et lance un premier programme. Les pages suivantes forment la référence du langage, dans l'ordre de la barre latérale. Chaque exemple de cette documentation est compilé et exécuté par la suite de tests du compilateur, et la sortie affichée en dessous est celle du programme.

> Les exemples affichent leurs résultats avec quelques outils, `puts`, `print` et `print_uint`, du fichier `doc/examples/lib/io.thrt`. Ils ne font pas partie du langage : thrust n'a pas encore de bibliothèque standard.
