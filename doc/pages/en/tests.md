# Tests

`thrust test` builds each file of the `tests` directory of a project and runs its tests, each one in a process of its own.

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

`test "<name>" … end` is a function without parameters nor results, named by a string: two tests of a file have two names. It is only allowed in the files of `tests/`, those that `thrust test` builds; elsewhere it is an error. A file of `tests/` is a program of its own: its tests replace `main` as its entry, so it can include the root file of an executable.

The files of `tests/` reach the files of every target of the project: `addin` looks in the directories of their root files and of their `include`, and in the dependencies of the project. The other files of `tests/` are found with `addin "./<file>"`; only the `.thrt` files right in `tests/` are built, those of its subdirectories are for them to include.

## assert

```text
assert "<message>" <condition> end
```

The block computes a `bool`, like `static_assert`, but when the program runs: it leaves one `bool` above the values it starts from (see [E0810](errors/compile-time)). When it is `false`, the test stops with `<file>:<line>:<column>: assertion failed: <message>` on the standard error and the code 102, after the functions of `#pragma atexit`, so what the test wrote comes first. `assert` is only allowed in a `test` block.

## Running the tests

A test passes when its process ends with the code 0: an `assert` that fails, an `unwrap` on a `none` or a program that stops with another code make it fail. `thrust test` prints a line for each test, then the output of the tests that failed and the code of those that did not stop on an `assert`, and ends with `N passed, M failed`:

```text
test tests/numbers.thrt: double ... ok
test tests/numbers.thrt: zero ... FAILED
/home/me/demo/tests/numbers.thrt:6:3: assertion failed: 0 stays 0
1 passed, 1 failed
```

It exits with 1 when a test failed. `thrust test <filter>` only runs the tests whose name contains the filter; `-s` only prints the tests that failed and the count; `--release` builds them in the release profile.
