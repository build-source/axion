# Projects, packages and editor

[Português (Brasil)](AXION_PROJECTS.pt-BR.md)

## Local packages

Each package contains a `axion.json` with name, exact SemVer version and exported source files. Dependencies point to local directories and specify exact versions.

```json
{
  "name": "app",
  "version": "1.0.0",
  "sources": ["src/main.ax"],
  "dependencies": {
    "math": {"version": "1.2.0", "path": "../math"}
  }
}
```

```bash
axion-pkg lock caminho/do/projeto
axion-pkg check caminho/do/projeto
axion-pkg bundle caminho/do/projeto > bundle.ax
```

The command `bundle` emits validated sources in dependency order for use with the CLI AXION.

The file `axion.lock` records versions and BLAKE3 hashes of manifests and sources. Version it along with the project. `check` rejects changes in content, divergent versions, cycles and duplicate function names. The resolver loads sources in dependency order into a shared namespace. After generating the bundle, the CLI can compile and execute pure scalar functions by name. The manager still does not consult remote registries and does not install packages over the network.

The initial library is in `stdlib/` and provides scalar math functions. Execute `axion-pkg check stdlib` to validate the lock and sources.

## VS Code

The official package includes `axion-lsp`. In the folder `editors/vscode`, execute `npm install` and open it in VS Code to start an extension development session. The configuration `axion.serverPath` accepts the absolute path of the executable when it is not in the PATH.

The server provides syntax and type diagnostics, keyword and function name autocompletion, and signature information when passing over function names in the same file. It uses full document synchronization over stdio. Navigation between files and renaming are not available.
