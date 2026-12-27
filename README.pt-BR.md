# AXION — linguagem de programação IA-first

[English](README.md)

AXION é uma linguagem de programação com sintaxe canônica, tipos, efeitos e contratos verificáveis. Este repositório reúne a especificação pública e os materiais para programar em AXION.

## Instalação

Os instaladores baixam o pacote oficial e verificam seu SHA-256. Os pacotes incluem CLI, MCP, LSP, gerenciador de pacotes e skill. Z3 é necessário para verificação formal.

**Linux x86-64**

~~~bash
curl -fsSL https://raw.githubusercontent.com/build-source/axion/main/install.sh -o axion-install.sh
bash axion-install.sh
export PATH="$HOME/.local/bin:$PATH"
axion --version
~~~

**Windows x86-64, PowerShell**

~~~powershell
Invoke-WebRequest -UseBasicParsing -Uri https://raw.githubusercontent.com/build-source/axion/main/install.ps1 -OutFile axion-install.ps1
.\axion-install.ps1
axion --version
~~~

O pacote Windows requer uma release que inclua o arquivo correspondente. Consulte [Releases](https://github.com/build-source/axion/releases) e o [guia de instalação](docs/INSTALLATION.pt-BR.md) para versões específicas, caminhos e requisitos. Examine os scripts antes de executá-los.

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

- [Especificação](docs/AXION_SPEC.pt-BR.md) e [dados](docs/AXION_DATA.pt-BR.md)
- [Exemplos](examples/) e [biblioteca padrão](stdlib/)
- [Testes](tests/) e [benchmarks](benchmarks/)
- [Skill para IA](skills/axion-language/) e [guia MCP](docs/AXION_MCP_GUIDE.pt-BR.md)
- [Projetos e editor](docs/AXION_PROJECTS.pt-BR.md)

## Como contribuir

Relate problemas e proponha recursos nas [issues](https://github.com/build-source/axion/issues). Para alterações em documentação, exemplos e outros materiais públicos, envie um pull request. Consulte o [guia de contribuição](CONTRIBUTING.pt-BR.md) para conhecer o processo de revisão e a forma de propor mudanças no compilador.

## Apoie o AXION ☕

Se o AXION ajudou você e quiser apoiar o desenvolvimento da linguagem, envie uma contribuição voluntária pelo Pix ou pela Wise. Qualquer valor é bem-vindo. Obrigado pelo apoio!

[Apoiar via PIX](https://nubank.com.br/cobrar/5w6zr/6b3130bd-aed9-43d2-9000-539f5e5eeb20)

[Apoiar via Wise](https://wise.com/pay/me/claudineid57)

Ou copie a chave Pix (aleatória)

```text
4615319d-c7e4-4d3d-a35a-adaff6cdb2f2
```
