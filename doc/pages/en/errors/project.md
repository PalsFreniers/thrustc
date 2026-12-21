# Project errors

The errors of `project.phrt`, see [Projects](projects).

## E1101: unknown block

`project.phrt` is made of a `project` block, of targets: `executable`, `static_library` and `shared_library`, and of `dependency` blocks, each written `<block> <name> as … end`.

```thrust
executabel demo as main "main.thrt" end
```

Name a block that exists:

```thrust
executable demo as main "main.thrt" end
```

## E1102: wrong setting

Each block takes the settings `main`, `entry`, `optimize`, `unsafe_arrays`, `freestanding`, `define`, `addin`, `link_arg`, `platform` and `output`, and the `project` block also `version`. Each setting takes a value of its kind: a string for a path, a name for `entry`, a name and words up to `end` for `define`.

```thrust
executable demo as main main.thrt end
```

Write the path as a string:

```thrust
executable demo as main "main.thrt" end
```

## E1103: target without its root file, or twice

Every target has a name of its own and a root file, `main`, which its compilation starts from; a project has at least one target.

```thrust
executable demo as end
```

Name the root file:

```thrust
executable demo as main "main.thrt" end
```

## E1104: wrong dependency

A dependency names the directory of another project with `path`, or its git repository with `git` and at most one `tag`, `branch` or `commit`, once, and that project has one library, `static_library` or `shared_library`: `addin "<dependency>/<file>"` looks in the directory of its root file. Two projects cannot depend on each other, and two dependencies with one name are the same project, and two git dependencies with one name come from one url, at one revision. The project of a dependency has a `version` that its requirement accepts. The repository must be cloned, and have the revision. The projects cannot link two versions of one library.

```thrust
dependency shapes as end
executable demo as main "main.thrt" end
```

Give the directory of its project, such as `path "../shapes"`, or remove it:

```thrust
executable demo as main "main.thrt" end
```

## W1101: git dependency over ssh

A git dependency cloned over ssh, with an url `ssh://…` or `user@host:path`, needs a key that the host knows: a public repository rarely lets anyone in that way, so the project does not build for its other users. It is cloned all the same.

```thrust
dependency json as git "git@example.invalid:json.git" end
executable demo as main "main.thrt" end
```

Give its https url, such as `git "https://example.com/json.git"`, or remove it:

```thrust
executable demo as main "main.thrt" end
```
