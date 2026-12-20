# Tests

`thrust test` construit chaque fichier du dossier `tests` d'un projet et lance ses tests, chacun dans un processus à part.

```text
demo/
  project.phrt
  src/main.thrt
  src/numbers.thrt
  tests/numbers.thrt
```

```thrust
addin "numbers"

test "double" assert "2 doubled is 4" 2 numbers::double 4 = end end

test "zero"
  assert "0 stays 0" 0 numbers::double 0 = end
end
```

## test

`test "<nom>" … end` est une fonction sans paramètres ni résultats, nommée par une chaîne : deux tests d'un fichier ont deux noms. Il n'est permis que dans les fichiers de `tests/`, ceux que `thrust test` construit ; ailleurs c'est une erreur. Un fichier de `tests/` est un programme à part : ses tests remplacent `main` comme point d'entrée, il peut donc inclure le fichier racine d'un exécutable.

Les fichiers de `tests/` atteignent les fichiers de toutes les cibles du projet : `addin` cherche dans les dossiers de leurs fichiers racines et de leurs `include`, et dans les dépendances du projet. Les autres fichiers de `tests/` se trouvent avec `addin "./<fichier>"` ; seuls les fichiers `.thrt` placés directement dans `tests/` sont construits, ceux de ses sous-dossiers servent à être inclus.

## assert

```text
assert "<message>" <condition> end
```

Le bloc calcule un `bool`, comme `static_assert`, mais quand le programme tourne : il laisse un `bool` au-dessus des valeurs dont il part (voir [E0810](errors/compile-time)). Quand il vaut `false`, le test s'arrête avec `<fichier>:<ligne>:<colonne>: assertion failed: <message>` sur la sortie d'erreur et le code 102, après les fonctions de `#pragma atexit` : ce que le test a écrit vient d'abord. `assert` n'est permis que dans un bloc `test`.

## Lancer les tests

Un test passe quand son processus finit avec le code 0 : un `assert` qui échoue, un `unwrap` sur un `none` ou un programme qui s'arrête avec un autre code le font échouer. `thrust test` affiche une ligne par test, puis la sortie des tests qui ont échoué et le code de ceux qui ne se sont pas arrêtés sur un `assert`, et finit par `N passed, M failed` :

```text
test tests/numbers.thrt: double ... ok
test tests/numbers.thrt: zero ... FAILED
/home/me/demo/tests/numbers.thrt:6:3: assertion failed: 0 stays 0
1 passed, 1 failed
```

Il sort avec 1 quand un test a échoué. `thrust test <filtre>` ne lance que les tests dont le nom contient le filtre ; `-s` n'affiche que les tests qui ont échoué et le compte ; `--release` les construit dans le profil release.
