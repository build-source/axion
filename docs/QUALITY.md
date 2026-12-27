# AXION Program Tests

[Português (Brasil)](QUALITY.pt-BR.md)

Execute the example suite with the installed compiler.

```bash
axion test tests/axion
axion test tests/axion_app
axion test tests/axion --verify --native
axion lint examples/properties.ax
```

Formal verification requires Z3 in the PATH. Files `*.fail.ax` declare the expected diagnosis on the first line.
