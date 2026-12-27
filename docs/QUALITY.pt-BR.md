# Testes de programas AXION

[English](QUALITY.md)

Execute a suíte de exemplos com o compilador instalado.

```bash
axion test tests/axion
axion test tests/axion_app
axion test tests/axion --verify --native
axion lint examples/properties.ax
```

A verificação formal requer Z3 no PATH. Arquivos `*.fail.ax` declaram o diagnóstico esperado na primeira linha.
