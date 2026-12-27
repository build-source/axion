# Projetos, pacotes e editor

[English](AXION_PROJECTS.md)

## Pacotes locais

Cada pacote contém um `axion.json` com nome, versão SemVer exata e arquivos fonte exportados. Dependências apontam para diretórios locais e especificam a versão exata.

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

O comando `bundle` emite os fontes validados em ordem de dependência para uso com a CLI AXION.

O arquivo `axion.lock` registra versões e hashes BLAKE3 dos manifestos e fontes. Versione-o junto ao projeto. `check` rejeita alterações no conteúdo, versões divergentes, ciclos e nomes de funções duplicados. A resolução carrega fontes em ordem de dependência em um namespace compartilhado. Após gerar o bundle, a CLI pode compilar e executar chamadas escalares puras por nome. O gerenciador ainda não consulta registries remotos e não instala pacotes pela rede.

A biblioteca inicial está em `stdlib/` e fornece funções escalares de matemática. Execute `axion-pkg check stdlib` para validar o lock e os fontes.

## VS Code

O pacote oficial inclui `axion-lsp`. Na pasta `editors/vscode`, execute `npm install` e abra-a no VS Code para iniciar uma sessão de desenvolvimento da extensão. A configuração `axion.serverPath` aceita o caminho absoluto do executável quando ele não estiver no PATH.

O servidor fornece diagnósticos de sintaxe e tipos, autocompletar de palavras-chave e nomes de funções, e informações de assinatura ao passar sobre nomes de funções no mesmo arquivo. Usa sincronização integral de documentos sobre stdio. A navegação entre arquivos e a renomeação não estão disponíveis.
