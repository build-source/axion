# AXION — linguagem de programação IA-first

AXION é uma linguagem de programação com sintaxe canônica, tipos, efeitos e contratos verificáveis. Este repositório reúne a especificação pública e os materiais para programar em AXION.

## Instalação

Baixe o pacote da versão desejada em [Releases](https://github.com/build-source/axion/releases). Verifique o SHA-256, extraia o pacote e execute `./install.sh`. O pacote Linux x86-64 inclui a CLI, MCP, LSP e o gerenciador de pacotes. Z3 é necessário para verificação formal.

## Primeiro programa

```lisp
(fn main
  (params)
  (eff (io))
  (ret void)
  (body
    (do (println "Olá, mundo!"))
    (return void)))
```

Salve como `main.ax` e execute

```bash
axion check main.ax
axion run main.ax
axion test tests/axion_app
```

## Conteúdo

- [Especificação](docs/AXION_SPEC.md) e [dados](docs/AXION_DATA.md)
- [Exemplos](examples/) e [biblioteca padrão](stdlib/)
- [Testes](tests/) e [benchmarks](benchmarks/)
- [Skill para IA](skills/axion-language/) e [guia MCP](docs/AXION_MCP_GUIDE.md)
- [Projetos e editor](docs/AXION_PROJECTS.md)

## Como contribuir

Relate problemas e proponha recursos nas [issues](https://github.com/build-source/axion/issues). Para alterações em documentação, exemplos e outros materiais públicos, envie um pull request. Consulte o [guia de contribuição](CONTRIBUTING.md) para conhecer o processo de revisão e a forma de propor mudanças no compilador.

## Apoie o AXION ☕

Se o AXION ajudou você e quiser apoiar o desenvolvimento da linguagem, envie uma contribuição voluntária pelo Pix. Qualquer valor é bem-vindo. Obrigado pelo apoio!

[Apoiar pelo Nubank](https://nubank.com.br/cobrar/5w6zr/6b3130bd-aed9-43d2-9000-539f5e5eeb20)

Ou copie a chave Pix (aleatória)

```text
4615319d-c7e4-4d3d-a35a-adaff6cdb2f2
```
