# thrust for Visual Studio Code

Syntax highlighting of `.thrt` files and of the project files `.phrt`, and the language server of the compiler (`thrust --lsp`):
diagnostics, go to definition, hover and completion.

Build the package, then install it:

```sh
npm install
npm run package
code --install-extension thrust-0.1.0.vsix
```

Settings: `thrust.path` is the compiler (default `thrust`, found in the `PATH`), `thrust.arguments`
the options given after `--lsp`, such as `["-I", "lib"]`.

License: the license of the thrust project.
