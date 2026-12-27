# Especificação Oficial da Linguagem AXION (v0.3)

[English](https://github.com/build-source/axion/blob/main/docs/AXION_SPEC.md)

Este documento foi desenhado para caber com folga na janela de contexto de um LLM e servir como fonte única de verdade para geração, verificação e revisão de código AXION.

## 1. Princípios de Design (IA-First)
1. **Gramática LL(1) Zero-Ambiguidade:** Todo nó composto inicia com um mnemônico único.
2. **Forma Canônica Única:** Sem açúcar sintático alternativo ou precedência implícita.
3. **ANF (A-Normal Form):** Cada passo intermediário é nomeado em `(let <nome> <tipo> <expr>)`.
4. **Contratos Locais:** Pré-condições `(pre ...)`, invariantes `(inv ...)`, regiões `(reg ...)` e efeitos `(eff ...)` ficam junto à função.
5. **Aplicações Standalone (v0.3):** Além de kernels numéricos de alto desempenho com verificação SMT e SIMD, AXION oferece strings nativas, JSON, coleções tipadas, controle de fluxo (`if`, `while`, `do`), módulos via `import`, banco JSON persistente, I/O de arquivos/console e servidor HTTP/1.1 embutido — tudo em arquivos `.ax`.

## 2. Gramática EBNF

A ordem das declarações é significativa. As formas genéricas e macros são expandidas para a AST concreta antes da verificação.

```ebnf
module      ::= import_decl* data_decl* (trait_decl | impl_decl)*
                (const_decl | macro_decl)* (generic_decl | specialize_decl)* fn_decl*
import_decl ::= '(' 'import' STRING ')'
data_decl   ::= '(' 'type' IDENT type ')'
              | '(' 'struct' IDENT field+ ')'
              | '(' 'enum' IDENT variant+ ')'
              | '(' ('generic_struct' | 'generic_enum') IDENT type_params member+ ')'
              | '(' 'instantiate' IDENT type_args IDENT ')'
field       ::= '(' IDENT type ')'
variant     ::= '(' IDENT type? ')'
member      ::= '(' IDENT type? ')'
type_params ::= '(' 'types' IDENT+ ')'
type_args   ::= '(' 'types' type+ ')'
trait_decl  ::= '(' 'trait' IDENT ('(' IDENT type_args type ')')+ ')'
impl_decl   ::= '(' 'impl' IDENT type ('(' IDENT IDENT ')')+ ')'
const_decl  ::= '(' 'const' IDENT expr ')'
macro_decl  ::= '(' 'macro' IDENT '(' 'params' IDENT* ')' expr ')'
generic_decl ::= '(' 'generic' type_params fn_decl ')'
specialize_decl ::= '(' 'specialize' IDENT type_args IDENT ')'
fn_decl     ::= '(' 'fn' IDENT params effects pre? ret post? body ')'
params      ::= '(' 'params' param* ')'
param       ::= '(' IDENT type ')'
effects     ::= '(' 'eff' effect* ')'
effect      ::= '(' ('pure' | 'alloc' | 'io' | 'ffi' | 'gpu') ')'
              | '(' 'simd' UINT32 ')'
pre         ::= '(' 'pre' expr ')'
ret         ::= '(' 'ret' type ')'
post        ::= '(' 'post' expr ')'
body        ::= '(' 'body' stmt* ')'

type        ::= scalar | narrow | IDENT | 'str' | 'json' | 'bigint' | 'atomic_u64'
              | '(' ('list' | 'map' | 'option' | 'task' | 'channel' | 'cell' | 'box' | 'iter') type ')'
              | '(' 'dyn' IDENT ')'
              | '(' 'result' type type ')'
              | '(' 'tuple' type+ ')'
              | '(' 'fn_type' type_args type ')'  (* zero parameters also allowed *)
              | '(' 'vec' scalar UINT32 ')'
              | '(' 'slice' scalar IDENT ')'
              | '(' 'mat' scalar IDENT IDENT ')'
              | '(' 'ptr' '(' 'reg' IDENT ')' perm '(' 'align' UINT32 ')' type ')'
scalar      ::= 'u64' | 'i64' | 'f32' | 'f64' | 'bool' | 'void'
narrow      ::= 'i8' | 'i16' | 'i32' | 'u8' | 'u16' | 'u32'
perm        ::= '(' ('ro' | 'rw') ')' | '(' 'frac' UINT32 UINT32 ')'

stmt        ::= '(' ('let' | 'try_let') IDENT type expr ')'
              | '(' 'set' IDENT expr ')'
              | '(' 'loop' '(' 'idx' IDENT type expr expr expr ')' inv? stmt* ')'
              | '(' 'reduce' IDENT type '(' 'idx' IDENT type expr expr ')' expr ')'
              | '(' 'if' expr '(' 'then' stmt* ')' ('(' 'else' stmt* ')')? ')'
              | '(' 'while' expr inv? stmt* ')'
              | '(' 'do' expr ')'
              | '(' ('break' | 'continue') ')'
              | '(' 'return' expr ')'
inv         ::= '(' 'inv' expr ')'
expr        ::= INT | FLOAT | STRING | IDENT | '(' IDENT expr* ')'
```

A gramática de expressões é estrutural. A aridade e os tipos dos operadores são validados pelo verificador. Em particular, `match` contém casos na forma `(case Variante nome expressão)`.

No máximo 64 parênteses podem estar abertos ao mesmo tempo. Exceder esse limite gera `E1013`. Uma expressão mais funda deve ser dividida com `let`, como na forma ANF.

Literais de string usam aspas duplas e aceitam escapes `\"`, `\\`, `\n`, `\r`, `\t` e `\0`. A variável curinga `_` pode ser repetida em `(let _ void <expr>)` sem entrar no escopo.

## 3. Regras de Segurança e Efeitos
- Uma função com `(eff (pure))` **não pode** conter operações de `io` ou `alloc` (nem chamar funções que as possuam).
- **Subtipagem algébrica de efeitos:** uma função chamadora pode invocar qualquer função cujos efeitos não-`pure` estejam contidos nos seus. Assim, `(eff (io))` pode chamar funções `(eff (pure))` ou `(eff (io))`, enquanto `(eff (pure))` **não pode** chamar funções `(eff (io))` (`E2001`).
- Ponteiros carregam região (`reg`), permissão (`ro`, `rw` ou `frac num den`) e alinhamento obrigatório em bytes (`align` potência de 2).
- `frac num den` exige `den > 0`, `num > 0` e `num <= den`.
- Toda variável usada em `(set x ...)` ou `(return x)` deve estar previamente declarada no escopo.
- Em laços `(loop (idx i ...) ...)`, a variável de índice `i` é introduzida automaticamente no escopo do corpo e do invariante `(inv ...)`.
- Uma função com tipo de retorno diferente de `void` deve garantir retorno em todos os caminhos; em `(if cond (then ...) (else ...))`, o retorno só é garantido quando ambos os ramos retornam.
- Parâmetros e retornos aceitam tipos de valor e recursos explicitamente tipados conforme as regras de cada operação. Consulte as seções 15 a 18 para limites e exemplos.

## 4. Códigos de Diagnóstico Estruturado (JSON)
| Prefixo / Código | Estágio | Significado |
| :--- | :--- | :--- |
| `E0xxx` | Lexer | Caractere inválido ou literal malformado |
| `E0005` | Lexer | Literal de string não terminado |
| `E0006` | Lexer | Sequência de escape inválida em literal de string |
| `E1xxx` | Parser | Violação da gramática LL(1) / keyword esperada |
| `E1013` | Parser | Profundidade máxima de parênteses excedida (64) |
| `E1014` | Parser | Literal de string esperado |
| `E2xxx` | Typeck | Erro de escopo, tipo, região, permissão, efeito ou assinatura |
| `E3xxx` | Verify (SMT) | Falha de prova formal / contra-exemplo CEGIS |
| `E5xxx` | Cranelift / Exec | Erro de ABI, alinhamento, limites ou pré-condição em execução |
| `E6xxx` | Runtime / CLI | Erro de execução ou entrada inválida |
| `E6002` | Runtime / CLI | JSON inválido ou comprimentos de arrays incompatíveis |

## 5. Exemplo Canônico
```lisp
(fn dot_f32
  (params
    (n   u64)
    (a   (ptr (reg r0) (ro) (align 64) (slice f32 n)))
    (b   (ptr (reg r1) (ro) (align 64) (slice f32 n))))
  (eff (pure) (simd 16))
  (pre (and (eq (mod n 16) 0) (disjoint r0 r1)))
  (ret f32)
  (body
    (let acc (vec f32 16) (vsplat f32 16 0.0))
    (loop (idx i u64 0 n 16)
      (inv (and (le i n) (eq (mod i 16) 0)))
      (let va (vec f32 16) (vload_proved a i))
      (let vb (vec f32 16) (vload_proved b i))
      (set acc (vfma va vb acc)))
    (let out f32 (vreduce_add acc))
    (return out)))
```

## 6. Verificação SMT

O `axion-verify` verifica a inicialização e a preservação dos invariantes, a positividade do passo e a ausência de overflow do índice. Os limites e o passo do laço são avaliados na entrada. O limite superior é exclusivo. A aritmética de expressões inteiras usa representação de 64 bits com wraparound.

A pré-condição deve aceitar pelo menos uma combinação de argumentos que também respeite as condições da ABI nativa. Se nenhuma existe, a obrigação `precondition_satisfiable` falha com `E3007` e o corpo não é avaliado, porque a função nunca executa e toda prova sobre ela seria vazia.

As pré-condições são hipóteses da prova. A preservação considera um estado arbitrário que satisfaz o invariante e a guarda. Um contraexemplo de indução pode representar um estado inalcançável. Após o laço, o invariante e a negação da guarda são usados nas obrigações seguintes.

O modo `QF_BV` usa bitvectors de 64 bits. O modo `QF_LIA` usa inteiros limitados e operações de redução modular para representar a mesma aritmética. Multiplicação em `QF_LIA` exige um operando literal. `mod` exige divisor literal positivo e usa resto com sinal para `i64`.

O verificador deriva da própria estrutura do laço que o índice é maior ou igual ao início. Para passos literais, também deriva que a distância até o início é múltipla do passo. Em `QF_BV` esse segundo fato é usado somente quando o passo é potência de dois. O invariante é opcional.

Cada `load`, `load_proved`, `vload_proved` e `store` gera a obrigação `memory_bounds`, que exige todos os elementos acessados dentro do comprimento da slice. Em uma matriz a obrigação tem um limite para cada índice. Cada chamada gera a obrigação `call_precondition` com os argumentos substituídos na pré-condição da função chamada. O resultado de uma chamada é arbitrário.

Uma slice é modelada por endereço e comprimento. As condições verificadas pela ABI nativa na entrada são hipóteses e incluem alinhamento, ausência de overflow do intervalo e separação de slices `rw`. `(disjoint r s)` significa que os intervalos em bytes não se sobrepõem ou que um deles é vazio.

Em `reduce`, cada termo é verificado para um índice arbitrário do intervalo e a soma é um valor arbitrário.

O conteúdo das slices e matrizes, os valores de ponto flutuante e os vetores são arbitrários na prova. Uma comparação de ponto flutuante pode ter qualquer resultado. Contratos não podem conter esses valores, leituras de memória ou chamadas. Uma aprovação garante os contratos inteiros e booleanos, os laços e os limites de memória, e não a correção numérica do resultado.

Tipos e operações fora desse subconjunto geram diagnóstico de recurso não suportado (por exemplo, regras de domínio puras sobre `u64`/`i64`/`bool` são verificadas diretamente enquanto handlers de `io`/`json`/`str`/`http` são validados por `axion-typeck` e testes executáveis). Um resultado desconhecido do solver ou uma falha de execução impede a aprovação.

## 7. Tipos, regiões e empréstimos lexicais

O verificador resolve operações escalares, vetoriais e chamadas puras por assinatura. Nomes reservados para operações internas são rejeitados. Ciclos de chamadas são aceitos quando todas as arestas do ciclo são chamadas finais sem pós-condições pendentes. Chamadas aceitam argumentos de valor (escalares, `str`, `json`, `(list T)`, `(map T)`) e ponteiros `ro` ou `rw` para slices ou matrizes, com retorno de valor. O argumento ponteiro deve ser uma variável disponível, com permissão compatível, alinhamento suficiente e dimensões correspondentes aos argumentos de comprimento. Para passar um proprietário `rw` a um parâmetro `ro`, crie antes um empréstimo `borrow_ro`. Argumentos exclusivos não podem ter empréstimos ativos nem compartilhar região com outro argumento ponteiro da chamada. A ABI verifica sobreposição dos intervalos exclusivos na entrada da função. As pré-condições de chamadas devem ser verificadas na execução ou provadas antes de eliminar a checagem.

Um ponteiro pode ser transferido com `(let q <tipo> (move p))`. Após a transferência, `p` fica indisponível. Um empréstimo usa `(borrow_ro p)` ou `(borrow_rw p)` na inicialização de uma variável de tipo ponteiro. O tipo de destino preserva região, alinhamento e tipo do elemento. Empréstimos somente leitura podem coexistir. Um empréstimo exclusivo exige permissão `rw` e bloqueia o acesso pelo proprietário. Um proprietário com empréstimos compartilhados não pode ser escrito ou transferido. Empréstimos locais não podem ser movidos ou reemprestados. Funções puras podem retornar visões de parâmetros nas condições da seção 33. O empréstimo local dura até o encerramento explícito ou o fim do bloco de declaração. Movimentos em laços e reatribuição de ponteiros são rejeitados conservadoramente.

Regiões com permissão exclusiva ou fracionária não podem aparecer em mais de um parâmetro ponteiro. Regiões distintas representam memória não sobreposta e essa condição deve ser garantida pelo chamador. Uma permissão fracionária deve ser positiva e no máximo 1. Permissões fracionárias concedem leitura.

`(load p i)` e `(store p i valor)` exigem checagem dinâmica de `i < len` no backend de memória. `store` tem tipo `void` e pode ser sequenciado com `(let _ void (store p i valor))` ou `(do (store p i valor))`. O backend nativo executa essas operações para slices `f32` e `f64` com permissões suportadas, usando checagens de limites. `load_proved` exige um índice de laço cujo limite superior é o comprimento imutável da slice. `vload_proved` exige também início zero, passo igual ao número de lanes e pré-condição de divisibilidade do comprimento. A prova estrutural não depende de invariantes declarados pelo programa. O backend deverá preservar a semântica de limites exclusivos e incremento sem overflow.

## 8. Reduções vetoriais

`(vreduce_add v)` soma as lanes da esquerda para a direita. `(vreduce_add_tree v)` soma a metade superior das lanes à metade inferior, lane a lane, e repete até restar um valor. Com quatro lanes, o resultado é `(v0 + v2) + (v1 + v3)`. As duas operações recebem um vetor numérico e retornam o tipo do elemento.

Em ponto flutuante cada soma arredonda uma vez. A ordem faz parte da semântica e nenhum backend pode alterá-la, portanto as duas operações podem diferir nos últimos bits. O sinal e o payload de um NaN não são especificados. Em inteiros a soma usa wraparound e as duas ordens produzem o mesmo valor.

A árvore permite somas simultâneas e é mais rápida. O limite do erro de arredondamento da redução cresce com o logaritmo do número de lanes, em vez de crescer com o próprio número. O número de lanes também define a ordem das somas do laço e faz parte do programa.

## 9. Reduções

`reduce` soma um termo para cada índice de um intervalo e declara o resultado.

```lisp
(fn dot_f32_reduce
  (params
    (n u64)
    (a (ptr (reg r0) (ro) (align 4) (slice f32 n)))
    (b (ptr (reg r1) (ro) (align 4) (slice f32 n))))
  (eff (pure))
  (ret f32)
  (body
    (reduce acc f32 (idx i u64 0 n)
      (fma (load_proved a i) (load_proved b i) acc))
    (return acc)))
```

A forma geral é `(reduce acc tipo (idx i u64 início fim) passo)`. O fim é exclusivo e um intervalo com início maior ou igual ao fim é vazio. O índice é somente leitura e existe apenas no passo. Depois do comando, `acc` é uma variável comum.

O passo aceita duas formas. Qualquer outra gera o diagnóstico `E2016`.

- `(add acc x)` soma o termo `x`. O tipo é `u64`, `i64`, `f32` ou `f64`.
- `(fma x y acc)` soma o produto `x * y` com um único arredondamento. O tipo é `f32` ou `f64`.

Os termos podem ler slices, chamar funções puras e usar outras variáveis. Eles não podem usar `acc`, portanto são independentes entre si. `load` checa o limite e `load_proved` exige que o fim seja o comprimento da slice. Se um termo falha, a função inteira falha.

### Operações escalares de aritmética e ponto flutuante

- `(idiv a b)` calcula a divisão inteira para `u64` ou `i64`.
- `(mod a lit)` calcula o resto inteiro com divisor literal positivo (`u64` ou `i64`).
- `(fma a b c)` calcula `a * b + c` com um único arredondamento.
- `(div a b)` calcula o quociente de ponto flutuante.
- `(sqrt a)` calcula a raiz quadrada.

`fma`, `div` e `sqrt` seguem a norma IEEE 754 e aceitam somente `f32` ou `f64`, com o mesmo tipo em todos os operandos. A divisão de ponto flutuante por zero resulta em infinito ou NaN e a raiz de um número negativo resulta em NaN.

### Comparação, seleção e conversões

- `(eq a b)` e `(ne a b)` aceitam valores do mesmo tipo: numéricos, `bool`, `str` ou `json`.
- `(select condição a b)` avalia os três operandos e retorna `a` quando a condição é verdadeira, ou `b` caso contrário. As alternativas têm o mesmo tipo comparável por igualdade: numérico, `bool`, `str` ou `json`.
- `(min a b)` e `(max a b)` recebem escalares numéricos do mesmo tipo. Usam comparação estrita e escolhem o segundo operando quando a comparação é falsa, inclusive em empates e comparações com NaN.
- `(abs a)` preserva o tipo. Para `u64` é a identidade. Para `i64`, o mínimo representável permanece igual por wraparound. Para floats, remove o sinal.
- `(cast tipo valor)` converte entre `u64`, `i64`, `f32` e `f64`. Entre inteiros de 64 bits preserva os bits. Conversões de float para inteiro truncam em direção a zero e saturam nos limites do destino, com NaN convertido em zero. Conversões para float seguem a precisão do destino.

O verificador SMT modela conversões entre inteiros exatamente. Valores provenientes de conversões de ponto flutuante são arbitrários na prova. Conversões envolvendo floats são rejeitadas em contratos verificados.

### Ordem padrão

Em ponto flutuante, somas em ordens diferentes podem ter resultados diferentes. A ordem faz parte da linguagem. Ela depende somente do número de elementos do intervalo e do tamanho `t` do tipo em bytes.

1. O intervalo é dividido em blocos de `32768 / t` elementos, que são 8.192 em `f32` e 4.096 em `f64`. O último bloco pode ser menor.
2. Um bloco tem `256 / t` somas parciais, que são 64 em `f32` e 32 em `f64`. Se ele tem menos de `512 / t` elementos, usa metade delas. Todas começam em -0.0. O elemento `k` do bloco é acrescentado à soma parcial `k mod quantidade`.
3. A metade superior das somas parciais é somada à metade inferior, e isso se repete até restar uma.
4. Os blocos são somados em árvore. O lado esquerdo tem a maior potência de dois menor que o número de blocos, e a regra se aplica de novo a cada lado.

A soma de um intervalo vazio é +0.0. O valor -0.0 não altera nenhuma soma, portanto uma soma parcial sem elementos não tem efeito.

O resultado tem os mesmos bits em qualquer backend e com qualquer número de threads, porque a divisão do trabalho não muda a ordem. O sinal e o payload de um NaN não são especificados. Em inteiros a soma usa wraparound e todas as ordens produzem o mesmo valor.

### Várias reduções

Um programa pode ter várias reduções do mesmo intervalo, como as três somas da similaridade de cosseno em `examples/cosine_f32.ax`. O compilador pode calcular todas em uma única leitura da memória. Cada soma mantém a sua ordem padrão, portanto os bits são os mesmos com ou sem essa otimização.

## 10. Matrizes

`(mat f32 linhas colunas)` descreve uma matriz de `linhas * colunas` elementos. Os elementos de uma linha são consecutivos na memória e a linha seguinte começa logo depois, sem espaço entre elas. As duas dimensões são parâmetros `u64`. Elas não podem mudar durante a função, como o comprimento de uma slice.

```lisp
(fn scores_f32
  (params
    (rows u64)
    (cols u64)
    (matrix (ptr (reg r0) (ro) (align 4) (mat f32 rows cols)))
    (query (ptr (reg r1) (ro) (align 4) (slice f32 cols)))
    (scores (ptr (reg r2) (rw) (align 4) (slice f32 rows))))
  (eff (pure))
  (ret u64)
  (body
    (loop (idx r u64 0 rows 1)
      (inv (le r rows))
      (reduce score f32 (idx i u64 0 cols)
        (fma (load_proved matrix r i) (load_proved query i) score))
      (let _ void (store scores r score)))
    (return rows)))
```

- Um acesso tem um índice para cada dimensão, a linha e depois a coluna: `(load m r c)`, `(store m r c valor)`, `(load_proved m r c)` e `(vload_proved m r c)`. Outra quantidade de índices gera `E2008`.
- Cada índice é comparado com a sua própria dimensão. Uma coluna fora do limite é um erro mesmo quando a posição existe na linha seguinte.
- `load_proved` e `vload_proved` exigem a prova dos dois índices. Os elementos de `vload_proved` são consecutivos na linha, portanto a prova do número de lanes vale para a coluna.
- Permissões, regiões e empréstimos são os mesmos das slices.

Na ABI a matriz é o endereço do primeiro elemento. A entrada da função rejeita dimensões cujo produto ultrapassa 64 bits ou o espaço de endereços. Na API Rust tipada a matriz é uma slice com todas as linhas. As suas dimensões continuam na assinatura, exceto as que alguma slice já traz.

Um laço que guarda um valor para cada linha é a forma recomendada para comparar um vetor com muitos outros. O compilador pode calcular várias linhas ao mesmo tempo e dividi-las entre os núcleos, sem mudar nenhum bit.

## 11. Aplicações Standalone (v0.3)

A partir da versão 0.3, AXION suporta aplicações completas 100% em arquivos `.ax`, incluindo CLIs, serviços HTTP REST/CRUD com persistência JSON e módulos compostos por `import`.

### 11.1 Módulos e `import`
No topo de um arquivo `.ax`, declarações `(import "caminho/relativo.ax")` incluem as funções de outros módulos `.ax` antes da checagem e execução pela CLI (`axion run`, `axion check`, `axion verify`, `axion test`).

### 11.2 Controle de Fluxo e Sequenciamento
- `(if cond (then stmt*) (else stmt*)?)`: avalia `cond` (`bool`) e executa apenas o ramo escolhido. O ramo `else` é opcional. Cada ramo tem seu próprio escopo léxico.
- `(while cond (inv expr)? stmt*)`: repete enquanto `cond` (`bool`) for verdadeira.
- `(do expr)`: avalia uma expressão (tipicamente para efeito colateral de `void`, como `println`, `fs_write`, `http_route`).
- `(let _ void expr)`: forma equivalente para descartar um resultado ou sequenciar efeitos; pode ser repetida no mesmo bloco.

### 11.3 Tipos de Aplicação
- `str`: string UTF-8 imutável.
- `json`: valor JSON dinâmico (`null`, `bool`, número, `str`, array ou objeto).
- `(list T)`: lista imutável/persistente de elementos do tipo de valor `T`.
- `(map T)`: mapa string→`T` de valores do tipo `T`.

Elementos de `list` e `map` não podem ser `void`, ponteiros, slices ou matrizes.

### 11.4 Builtins Puros (não exigem `(io)`)
| Categoria | Assinaturas |
| :--- | :--- |
| Matemática e comparação | `add`, `sub`, `mul`, `idiv(a,b)->u64\|i64`, `mod(a,lit)->u64\|i64`, `eq`, `ne`, `lt`, `le`, `gt`, `ge`, `and`, `or`, `not`, `select(c,a,b)`, `min`, `max`, `abs`, `cast(ty,x)`, `fma`, `div`, `sqrt` |
| Strings | `str_len(s)->u64`, `str_concat(a,b,...)->str`, `str_eq(a,b)->bool`, `str_contains(a,b)->bool`, `str_starts_with(a,b)->bool`, `str_ends_with(a,b)->bool`, `str_trim(s)->str`, `str_lower(s)->str`, `str_upper(s)->str`, `str_slice(s,start,end)->str`, `str_replace(s,from,to)->str`, `str_split(s,sep)->(list str)`, `str_from_u64(x)->str`, `str_from_i64(x)->str`, `str_from_f64(x)->str`, `str_from_bool(x)->str`, `str_to_u64(s)->u64`, `str_to_i64(s)->i64`, `str_to_f64(s)->f64`, `str_is_u64(s)->bool`, `str_is_i64(s)->bool` |
| JSON | `json_obj()->json`, `json_arr()->json`, `json_null()->json`, `json_from_str(s)->json`, `json_from_u64(x)->json`, `json_from_i64(x)->json`, `json_from_f64(x)->json`, `json_from_bool(x)->json`, `json_parse(s)->json`, `json_valid(s)->bool`, `json_stringify(j)->str`, `json_type(j)->str`, `json_as_str(j)->str`, `json_get(j,k)->json`, `json_del(j,k)->json`, `json_set(j,k,v)->json`, `json_has(j,k)->bool`, `json_push(j,v)->json`, `json_at(j,i)->json`, `json_len(j)->u64`, `json_as_u64(j)->u64`, `json_as_i64(j)->i64`, `json_as_f64(j)->f64`, `json_as_bool(j)->bool`, `json_keys(j)->(list str)` |
| Builders HTTP | `http_json(status:u64, body:json)->json`, `http_text(status:u64, body:str)->json`, `http_status(status:u64)->json` |
| Coleções | `list_new(T)->(list T)`, `list_push(xs,v)->(list T)`, `list_get(xs,i)->T`, `list_set(xs,i,v)->(list T)`, `list_len(xs)->u64`, `list_remove(xs,i)->(list T)`, `map_new(T)->(map T)`, `map_set(m,k,v)->(map T)`, `map_get(m,k)->T`, `map_has(m,k)->bool`, `map_del(m,k)->(map T)`, `map_keys(m)->(list str)`, `map_len(m)->u64` |

### 11.5 Builtins de I/O (exigem `(eff (io))`)
| Categoria | Assinaturas |
| :--- | :--- |
| Console e processo | `print(s)->void`, `println(s)->void`, `read_line()->str`, `env_get(k,def)->str`, `args_len()->u64`, `args_get(i)->str`, `time_now_ms()->u64` |
| Sistema de arquivos | `fs_read(p)->str`, `fs_write(p,c)->void`, `fs_exists(p)->bool`, `fs_delete(p)->bool` |
| Banco JSON persistente | `db_open(p)->str`, `db_insert(db,tbl,rec)->json`, `db_get(db,tbl,id)->json`, `db_list(db,tbl)->json`, `db_update(db,tbl,id,rec)->json`, `db_delete(db,tbl,id)->bool`, `db_has(db,tbl,id)->bool`, `db_count(db,tbl)->u64` |
| Servidor HTTP/1.1 | `http_new()->str`, `http_route(r,method,pattern,handler)->void`, `http_listen(r,addr)->void`, `http_dispatch(r,method,path,body[,headers])->json` |

### 11.6 Contrato de `http_route`
Em `(http_route router method pattern handler)`:
- Todos os quatro argumentos têm tipo `str`.
- Quando `handler` é um literal de string, o verificador estático (`axion-typeck`) exige que a função exista no mesmo módulo, possua assinatura `(params (req json))` → `(ret json)` e que todos os seus efeitos não-`pure` estejam declarados na função chamadora.
- `http_listen` serve o roteador em HTTP/1.1 no endereço indicado (ex.: `"127.0.0.1:8080"`).
- `http_dispatch` executa uma requisição em memória diretamente contra o roteador, ideal para testes de integração 100% em `.ax`.

## 12. Aliases de tipo e armazenamento SQLite

Uma declaração `(type Nome tipo)` define um alias transparente no arquivo, antes das funções e depois dos imports. O tipo deve ser builtin ou um alias anterior. Aliases são locais ao arquivo, não criam tipos nominais e são expandidos antes da checagem e do hash. Um alias escalar também pode ser usado como elemento de slice ou matriz. Nomes duplicados e nomes de tipos internos são rejeitados com E1015.

```lisp
(type Contagem u64)
(fn incremento (params (n Contagem)) (eff (pure)) (ret Contagem)
  (body (return (add n 1))))
```

As funções `db_*` selecionam SQLite para caminhos terminados em `.sqlite` ou `.sqlite3`. Os demais caminhos preservam o armazenamento JSON existente. SQLite usa WAL, chave indexada por coleção e ID, transações para inserção e uma sequência por coleção. O corpo de cada documento continua sendo JSON. Um arquivo JSON existente não é convertido automaticamente. Faça backup e migre seus dados explicitamente antes de mudar o caminho. A API atual fornece operações por documento, sem consultas SQL arbitrárias.

## 13. BuildDB Gateway

As operações `builddb_*` são I/O e exigem `(eff (io))`. O cliente usa a Data API HTTP do Gateway BuildDB com autenticação Bearer. O primeiro argumento é a origem HTTPS do gateway. HTTP é aceito somente em endereços IP de loopback para desenvolvimento. O segundo argumento é o token sem o prefixo Bearer e o terceiro é a coleção.

| Operação | Argumentos adicionais | Destino |
| --- | --- | --- |
| `builddb_get` | id | GET /v1/collections/{coleção}/docs/{id} |
| `builddb_insert` | objeto JSON | POST /v1/collections/{coleção}/docs |
| `builddb_put` | id, objeto JSON | PUT /v1/collections/{coleção}/docs/{id} |
| `builddb_delete` | id | DELETE /v1/collections/{coleção}/docs/{id} |
| `builddb_query` | objeto JSON de consulta | POST /v1/collections/{coleção}/query |

Todos retornam `json` com `status`, `ok` e `body`. Verifique `ok` antes de usar o corpo. O status 202 pode indicar aprovação pendente e retorna `ok=false`. Erros HTTP preservam o status e o corpo. Falhas de transporte, TLS, resposta inválida ou resposta acima de 4 MiB geram diagnóstico E5040. Redirecionamentos não são seguidos. Não registre tokens em código ou logs.

O exemplo [builddb_crud.ax](https://github.com/build-source/axion/blob/main/examples/builddb_crud.ax) lê BUILDDB_GATEWAY e BUILDDB_TOKEN do ambiente. Use credenciais com permissões mínimas. A consulta usa o formato estruturado do Gateway e está sujeita às políticas de acesso e RLS. Esta integração não implementa o protocolo binário Wire, transações entre requisições HTTP ou criptografia de campos no cliente.

## 14. Controle de laços

`(break)` encerra o laço mais interno. `(continue)` avança para a próxima iteração. Ambos são válidos dentro de `loop` e `while`; fora deles geram E2017. O runtime e o backend numérico nativo executam esses comandos no subconjunto suportado. A verificação SMT ainda os rejeita.

## 15. Tipos de domínio e especialização

`(struct Event (id u64) (title str))` declara um tipo nominal. Construa com
`(new Event 1 "Encontro")`, leia com `(field event title)` e produza uma cópia
com `(with event title "Novo")`. `(enum Status (Ready) (Failed str))` declara
variantes, construídas por `(variant Status Failed "erro")` ou
`(variant Status Ready)`. Use `(match status (case Ready _ ...) (case Failed reason ...))`.
Todos os casos devem estar presentes. O curinga descarta o conteúdo da variante.

`(option T)` usa `(some valor)` e `(none)`. `(result T E)` usa
`(ok valor)` e `(err erro)`. O tipo esperado é necessário quando um dos
tipos não pode ser inferido. `(try_let value T expressão)` extrai um Ok ou
retorna imediatamente o Err da função. A função deve retornar um Result
com o mesmo tipo de erro. Erros de execução continuam sendo diagnósticos
estruturados do runtime.

`(generic_struct Pair (types A B) (first A) (second B))` seguido de
`(instantiate Pair (types u64 str) CountPair)` cria um tipo concreto.
`generic_enum` funciona da mesma forma para variantes. Funções usam
`(generic (types T) (fn identity ...))` e
`(specialize identity (types u64) identity_u64)`. A especialização é explícita.
Não há inferência automática, parâmetros constantes ou tipos genéricos recursivos.
Declarações genéricas são locais ao arquivo.

Traits descrevem métodos puros. `(trait Described (describe (types Self) str))`
e `(impl Described Event (describe describe_event))` permitem
`(dispatch Described Event describe event)`. A implementação aponta para uma
função com assinatura compatível. O despacho é resolvido na análise da fonte.
Objetos de trait também estão disponíveis na seção 21.

`(tuple u64 str)` é construído com `(tuple 1 "a")` e acessado por
`(tuple_get pair 0)`, com índice literal. Inteiros estreitos são tipos de
valor do interpretador, com aritmética modular na largura declarada.
Use `(cast i32 x)` para conversão explícita. O suporte nativo e SMT desses
tipos ainda é limitado.

Veja [domain_types.ax](https://github.com/build-source/axion/blob/main/examples/domain_types.ax) e
[generics_traits.ax](https://github.com/build-source/axion/blob/main/examples/generics_traits.ax).

## 16. Funções, contratos e expansão

`(fnref f)` cria um valor de função pura. `(capture f a b)` fixa os primeiros
argumentos de uma função pura e `(apply f x)` aplica os restantes.
O tipo é `(fn_type (types u64) u64)`. Para listas, use
`(list_map f xs)`, `(list_filter predicate xs)` e
`(list_fold f initial xs)`. `(parallel_map f xs)` preserva a ordem e usa
um pool de threads. Funções com efeitos não podem ser capturadas por `fnref`
ou `capture`.

A pós-condição vem depois de `(ret T)`. O nome `result` representa o retorno e
os parâmetros representam seus valores de entrada. O interpretador verifica a
pós-condição em cada retorno. O verificador SMT suporta o fragmento escalar
verificável. O backend C verifica pós-condições em execução. A cobertura do Cranelift depende do subconjunto compilado. Chamadas recursivas diretas ou mútuas em posição de retorno usam um trampoline.
Ciclos com chamadas não finais ou pós-condições pendentes são rejeitados.

`(const Factor 3)` e `(constant Factor)` substituem um literal. Uma macro
`(macro square (params x) (mul x x))` é usada por `(expand square 4)`.
A expansão aceita um conjunto restrito de operadores puros e é limitada em
profundidade. Constantes escalares calculadas aceitam operações inteiras verificadas
(add, sub, mul, idiv, mod), comparações, operações booleanas, select e
str_concat. Referências a constantes anteriores usam `(constant Nome)`.
A aritmética constante usa inteiros assinados de 64 bits com checagem de
overflow. Overflow e divisores inválidos são rejeitados na compilação. Derivação
automática e reflexão ainda não estão disponíveis.

Veja [functional.ax](https://github.com/build-source/axion/blob/main/examples/functional.ax).

## 17. Tarefas e sincronização

As operações desta seção exigem `(eff (io))`. Declare `(channel T)` e crie
com `(channel_new)` em contexto tipado. `(channel_send ch value)` retorna
false quando o canal está fechado ou cheio. `(channel_recv ch)` bloqueia
até receber um valor ou até o canal fechado ficar vazio e retorna Option.
`(channel_close ch)` fecha o canal e acorda os leitores. A fila tem limite de
65.536 mensagens.

`(task_spawn (fnref f) args...)` inicia uma função pura. Para funções com
efeitos use `(task_spawn_io nome args...)` e declare seus efeitos no chamador.
`(task_await job)` aguarda o resultado e só pode ser usado uma vez por
tarefa. `(task_cancel job)` solicita cancelamento cooperativo. Ao liberar o
último handle, o runtime solicita cancelamento e aguarda a thread. Operações
externas bloqueantes podem atrasar a conclusão. Tarefas não estão disponíveis
com limite de fuel compartilhado. Futures com `await` usam o executor Tokio
conforme a seção 32. `parallel_map` usa um pool reutilizável para trabalho puro.

`(cell_new value)` cria uma célula compartilhada de tipo `(cell T)`.
`cell_get`, `cell_set` e `cell_swap` sincronizam acesso por RwLock interno.
Cada operação é indivisível, mas uma sequência de chamadas não é uma transação.

`(atomic_new 0)` cria `atomic_u64`. Use `(atomic_load x "acquire")`,
`(atomic_store x 4 "release")` e `(atomic_add x 1 "seq_cst")`. A soma retorna
o valor anterior e opera modularmente. A ordenação é um literal verificado
estaticamente. Load aceita relaxed, acquire e seq_cst. Store aceita relaxed,
release e seq_cst. Add aceita também acq_rel.

Veja [tasks.ax](https://github.com/build-source/axion/blob/main/examples/tasks.ax) e
[synchronization.ax](https://github.com/build-source/axion/blob/main/examples/synchronization.ax).

## 18. Serviços e interoperabilidade

`(time_format_utc millis)` retorna `(result str str)` em RFC 3339 UTC.
`(time_parse_utc texto)` retorna `(result u64 str)` em milissegundos desde
1970. São operações puras. Datas anteriores à época são rejeitadas.

`(process_run programa args)` exige io, recebe `(list str)` e retorna JSON
com success, code, stdout, stderr e truncated. Não utiliza shell. Cada fluxo
é limitado a 4 MiB na captura. O processo pode bloquear até terminar.

`(http_request método url corpo)` exige io e retorna JSON com status e body.
Aceita HTTP e HTTPS, sem redirecionamento, com timeout de 15 segundos e limite
de resposta de 4 MiB. O corpo é texto UTF-8. Erros de transporte geram
diagnóstico estruturado.

`(ffi_call biblioteca símbolo palavras)` exige `(eff (io) (ffi))` e recebe
`(list u64)`. Retorna JSON com status e word. Use somente bibliotecas nativas
confiáveis com símbolo que implemente exatamente
`int32_t symbol(const uint64_t *args, uint64_t *result)`. A lista precisa ter
a quantidade esperada pela função. A biblioteca não pode reter os ponteiros.
Carregar código nativo incompatível pode encerrar o processo ou corromper
memória. A API não infere assinaturas C, tamanho ou layout de estruturas.

## 19. Matemática adicional

`math_sin`, `math_cos`, `math_tan`, `math_exp`, `math_ln` e
`math_log2` recebem f32 ou f64. `math_pow` e `math_atan2` recebem dois
operandos do mesmo tipo. Ângulos são expressos em radianos. Os resultados
seguem as funções de ponto flutuante da plataforma e podem incluir NaN.

`(random_u64 seed)` calcula uma saída determinística SplitMix64 para o estado
fornecido. Não é um gerador criptográfico. `stats_mean` e `stats_variance`
recebem `(list f64)` e retornam `(option f64)`. A variância é populacional.
Listas vazias ou valores não finitos produzem None.

`complex_add` e `complex_mul` operam sobre `(tuple f64 f64)`, com a parte
real primeiro. `(fft valores inversa)` recebe uma lista desses pares e um
booleano. Retorna `(result (list (tuple f64 f64)) str)`. A transformada
radix-2 aceita comprimentos de 1 a 65.536, em potências de dois. A inversa
normaliza pelo comprimento. Consulte [math.ax](https://github.com/build-source/axion/blob/main/examples/math.ax).

## 20. Formatos e compressão

As conversões retornam `(result T str)` para permitir tratamento de entradas
inválidas. Todas são puras.

| Operação | Entrada | T |
| --- | --- | --- |
| `csv_parse` | str | (list (list str)) |
| `csv_stringify` | (list (list str)) | str |
| `base64_encode` | (list u64) | str |
| `base64_decode` | str | (list u64) |
| `gzip_compress` | (list u64) | (list u64) |
| `gzip_decompress` | (list u64) | (list u64) |
| `msgpack_encode` | json | (list u64) |
| `msgpack_decode` | (list u64) | json |
| `cbor_encode` | json | (list u64) |
| `cbor_decode` | (list u64) | json |

Cada byte deve estar entre 0 e 255. A lista binária e o resultado descomprimido
têm limite de 1 MiB. CSV aceita campos entre aspas, aspas duplicadas e quebras
de linha em campos. Não há tratamento especial de cabeçalho. A saída usa
campos entre aspas e CRLF. O limite é de 4 MiB de texto e 100.000 campos.

MessagePack e CBOR usam o modelo de dados JSON. Valores binários nativos,
tags e chaves que não sejam strings não fazem parte da interface. A conversão
limita os dados binários e o texto a 1 MiB, com até 100.000 elementos e
64 níveis de aninhamento.

## 21. Objetos de trait e valores alocados

`(dyn Labelled)` representa um objeto de trait. Cada método deve receber
`Self` como primeiro parâmetro e não pode usar `Self` nos demais parâmetros
ou no retorno. As implementações devem apontar para funções puras.
`(dyn_new Labelled Event event)` empacota um valor concreto e
`(dyn_call object label)` seleciona a implementação em execução. Argumentos
adicionais vêm depois do nome do método. Veja
[dynamic_traits.ax](https://github.com/build-source/axion/blob/main/examples/dynamic_traits.ax).

`(box T)` armazena um valor no heap com contagem de referências.
`(box_new value)` cria a caixa, `(box_get box)` obtém o valor e
`(box_with box value)` cria uma nova caixa. As caixas são imutáveis e podem
ser compartilhadas. Um tipo nominal pode conter uma caixa de seu próprio tipo,
permitindo estruturas recursivas finitas.

## 22. Inteiros de precisão arbitrária

`bigint` usa inteiros de precisão arbitrária com limite operacional de
65.536 bits. `big_parse` recebe uma string decimal e retorna
`(result bigint str)`. `big_add`, `big_sub`, `big_mul` e `big_div`
retornam o mesmo tipo de resultado. A divisão trunca em direção a zero e
rejeita divisor zero. `big_cmp` retorna i64 com -1, 0 ou 1.
`big_format` retorna a representação decimal.

## 23. Rede e sistema operacional

As operações abaixo exigem `(eff (io))` e retornam `(result T str)`.
Os handles de rede são strings válidas apenas no runtime que os criou.
Feche-os com `net_close` quando terminar. O runtime libera os demais ao sair.

| Operação | Argumentos | T |
| --- | --- | --- |
| `net_dns` | endereço host:porta | (list str) |
| `net_tcp_connect`, `net_tcp_listen`, `net_udp_bind` | endereço | str |
| `net_tcp_accept`, `net_local_addr` | handle | str |
| `net_tcp_send` | handle, bytes | u64 |
| `net_tcp_recv` | handle, máximo | (list u64) |
| `net_udp_send` | handle, destino, bytes | u64 |
| `net_udp_recv` | handle, máximo | (tuple str (list u64)) |
| `net_close` | handle | bool |

TCP pode retornar leituras parciais e lista vazia no fim da conexão. UDP retorna
o endereço de origem e rejeita datagramas maiores que o limite solicitado.
Operações de socket usam timeout de cinco segundos. A resolução DNS depende
do resolvedor do sistema. São permitidos até 1.024 handles e 1 MiB por leitura.
Cada byte deve estar entre 0 e 255.

| Operação | Argumentos | T |
| --- | --- | --- |
| `sys_mkdir`, `sys_remove_dir`, `sys_remove_file` | caminho | bool |
| `sys_read_dir` | caminho | (list str) |
| `sys_join`, `sys_rename` | caminho, caminho | str ou bool respectivamente |
| `sys_parent`, `sys_canonicalize` | caminho | str |
| `sys_metadata` | caminho | json |
| `sys_permissions` | caminho, modo POSIX decimal | bool |
| `sys_read_bytes` | caminho | (list u64) |
| `sys_write_bytes` | caminho, bytes | bool |
| `sys_monotonic_ms` | nenhum | u64 |

Os nomes de diretório são ordenados. A remoção de diretório exige que esteja
vazio. A leitura e escrita binárias têm limite de 1 MiB. Permissões POSIX
retornam erro em plataformas sem suporte. O relógio monotônico mede o tempo
desde a criação do runtime.

## 24. Coleções adicionais

`list_reverse`, `list_sort`, `list_concat`, `list_prepend` e
`list_slice` produzem novas listas. `(list_slice xs inicio fim)` usa intervalo
semiaberto e sinaliza índices inválidos. `list_sort` aceita números e strings,
com ordenação total de floats. Os mapas usam chaves string ordenadas.
A biblioteca `stdlib/src/collections.ax` fornece exemplos de pilha, fila,
deque, fila de prioridade e conjunto de strings.

## 25. Executáveis e pacotes assinados

No Linux, `axion package programa.ax executavel` cria um executável independente
com a AST verificada e o runtime embutidos. O arquivo exige as bibliotecas de
sistema do binário AXION utilizado. O programa recebe argumentos por
`args_get`. O checksum BLAKE3 detecta corrupção e não autentica o executável.
Este formato executa a aplicação no interpretador embutido. O comando
`axion build` continua gerando objetos nativos para o subconjunto suportado.

```sh
axion-pkg keygen private.pk8 public.key
axion-pkg publish-signed ./projeto ./registro private.pk8
axion-pkg fetch-signed https://registro.exemplo demo 1.0.0 HASH_BLAKE3 ./destino public.key
```

A assinatura Ed25519 é destacada em `.axpkg.sig` e autentica um identificador
de domínio e o hash BLAKE3 do arquivo. Distribua a chave pública por um canal
confiável. Proteja a chave privada. A publicação ainda exige pacote sem
dependências.

### 23.1 WebSocket

`net_ws_connect` recebe uma URL `ws://` ou `wss://` e retorna um handle.
O cliente WSS valida certificados usando raízes públicas. Para aceitar uma
conexão, crie um listener com `net_tcp_listen` e passe seu handle a
`net_ws_accept`. O servidor aceita WebSocket sobre TCP sem TLS.
`net_ws_send` recebe handle e texto e retorna bool. `net_ws_recv` retorna
texto. Todas retornam Result e exigem io. Mensagens binárias não são aceitas.
O limite por mensagem é 1 MiB. Use `net_close` para liberar o handle.

## 26. Iteradores preguiçosos

O tipo `(iter T)` representa um cursor persistente. As operações são puras
quando seus callbacks são funções puras.

| Operação | Entrada | Saída |
| --- | --- | --- |
| `iter_range` | início u64, fim u64 | (iter u64) |
| `iter_from_list` | (list T) | (iter T) |
| `iter_map` | função T → U, (iter T) | (iter U) |
| `iter_filter` | função T → bool, (iter T) | (iter T) |
| `iter_next` | (iter T) | (option (tuple T (iter T))) |
| `iter_collect` | (iter T) | (result (list T) str) |

O fim do intervalo é exclusivo. Map e filter executam seus callbacks ao
consumir o cursor. `iter_next` retorna o valor e o próximo cursor. O cursor
original permanece válido. A composição aceita até 64 etapas. Cada consumo
examina até 1.000.000 de elementos de origem. A coleta limita a saída a
100.000 elementos e retorna Err ao exceder o limite. Consulte
[iterators.ax](https://github.com/build-source/axion/blob/main/examples/iterators.ax).

## 27. PostgreSQL

As operações exigem `(eff (io))` e retornam `(result T str)`.

| Operação | Argumentos | T |
| --- | --- | --- |
| `pg_connect` | URL PostgreSQL | str |
| `pg_connect_ca` | URL, certificados CA em PEM | str |
| `pg_query` | handle, SQL SELECT, (list str) | json |
| `pg_execute` | handle, SQL, (list str) | u64 |
| `pg_close` | handle | bool |

A conexão exige TLS com validação do certificado e do nome do servidor.
`pg_connect` usa raízes públicas. `pg_connect_ca` usa somente as autoridades
fornecidas. A URL deve conter um host TCP e banco, sem parâmetros de consulta.
Leia credenciais do ambiente. Os handles são locais ao runtime e devem ser
fechados ao terminar.

Os parâmetros são enviados separadamente do SQL como texto. Use `$1::text`
e conversões explícitas quando necessário, por exemplo `$1::text::bigint`.
`pg_query` recebe uma consulta que possa ser usada como subconsulta e retorna
um array JSON de linhas. `pg_execute` retorna a contagem de linhas afetadas.
Há limites de 64 parâmetros, 64 KiB por parâmetro e SQL, 1.000 linhas por
consulta, 16 KiB por linha e 4 MiB de resultado. A conexão usa timeouts
iniciais de cinco segundos para conexão, instruções e locks.

O teste de integração real exige `AXION_TEST_POSTGRES_URL` e
`AXION_TEST_POSTGRES_CA`, sendo a segunda variável o caminho do arquivo PEM.

O teste de integração é executado na suíte do compilador com essas variáveis configuradas.

## 28. Análise e testes de propriedades

```sh
axion lint programa.ax
axion lint programa.ax --deny-warnings
axion property examples/properties.ax add_commutes 42 1000
axion fuzz 42 10000
```

O lint informa variáveis não usadas e código inalcançável com códigos e spans
de função quando disponíveis. Nomes iniciados por `_` são ignorados.
`--deny-warnings` torna os avisos falhas do comando.

Uma propriedade é uma função pura que retorna bool e recebe até oito valores
u64, i64 ou bool. O gerador usa a semente informada, inclui valores de borda
e reduz contraexemplos encontrados. Casos que violam a pré-condição são
contados como ignorados. A execução tem limite de combustível por caso.
O fuzzing de mutação cobre lexer, parser, typechecker e hash, com semente
reproduzível. Ele ainda não usa cobertura de código para orientar mutações.

## 29. Álgebra linear da biblioteca padrão

`stdlib/src/linalg.ax` oferece produto escalar, soma e escala de vetores,
transposição e multiplicação de matrizes f64 em ordem de linhas. As funções
retornam Result e validam dimensões. Os exemplos usam listas persistentes e
são adequados a matrizes pequenas. Para kernels grandes, consulte o backend
numérico e as matrizes tipadas da seção 10.

## 30. WebAssembly

`axion wasm programa.ax funcao saida.wasm` gera um módulo WebAssembly
validado para a função selecionada. O export tem o mesmo nome da função.
O backend aceita funções escalares puras sem contratos, chamadas diretas
acíclicas, aritmética básica, comparações, if, while, break e continue.
Instruções fora desse subconjunto geram E5060.

u64 e i64 usam o tipo WebAssembly i64. Em JavaScript, use BigInt e
`BigInt.asUintN(64, valor)` para interpretar resultados u64. Bool usa i32
com valores 0 e 1. f32 e f64 usam os tipos correspondentes. O backend
não oferece ainda memória linear para valores compostos ou componentes WASI.

## 31. Protobuf Value

`proto_encode` converte JSON em bytes compatíveis com
`google.protobuf.Value`. `proto_decode` faz a conversão inversa.
Ambas retornam `(result T str)` e são puras. O formato usa a representação
padrão de Struct e ListValue. O limite binário é 1 MiB.

Protobuf Value representa números como double. A codificação rejeita inteiros
fora do intervalo exato de ±2^53. A decodificação rejeita números não finitos.
Objetos são codificados com chaves ordenadas. A interface cobre o tipo padrão
Value e ainda não compila esquemas `.proto` definidos pelo usuário.

## 32. Futures e espera assíncrona

`(async nome argumentos...)` cria um futuro preguiçoso para uma função
declarada. Os efeitos da função devem estar declarados no chamador.
`async`, `async_delay`, `async_join` e `await` exigem io.
`(await futuro)` executa o futuro. `(async_join a b)` cria um
futuro cujo resultado é uma tupla com os resultados de a e b. A espera
conduz ambos concorrentemente. `(async_delay milissegundos valor)` cria
um temporizador assíncrono com limite de um dia.

```lisp
(fn dobro (params (n u64)) (eff (pure)) (ret u64)
  (body (return (mul n 2))))
(fn main (params) (eff (io)) (ret (tuple u64 u64))
  (body
    (let a (future u64) (async dobro 7))
    (let b (future u64) (async_delay 20 3))
    (return (await (async_join a b)))))
```

Futuros são reutilizáveis. Cada espera repete a execução e seus efeitos.
Funções com `await` no corpo podem suspender em expressões, condições e
laços. Operações síncronas continuam executando em
threads bloqueantes. Chamadas inteiramente síncronas têm limite de 16
execuções assíncronas simultâneas. A espera não está disponível com
combustível compartilhado. Contratos, limites e passos de redução exigem
expressões puras. Expressões suspensas cujo tipo não pode ser inferido
ainda retornam E5045.

## 33. Encerramento de empréstimos

`(do (end_borrow q))` encerra um empréstimo local ativo no escopo da função.
Após o encerramento, o nome q não pode ser usado e o proprietário recupera
a permissão correspondente. Empréstimos compartilhados múltiplos precisam
ser encerrados individualmente. O verificador rejeita encerramentos
duplicados e encerramentos dentro de ramos ou laços.

Uma função pura sem contratos pode retornar uma visão `borrow_ro` ou
`borrow_rw` de um parâmetro de ponteiro. Todos os retornos devem emprestar
o mesmo parâmetro e preservar região, alinhamento e tipo do elemento.
O chamador associa a visão a uma variável e mantém o proprietário
emprestado até encerrá-la. O backend nativo suporta essas visões no
subconjunto de memória que compila. O modelo continua lexical e cobre
slices e matrizes. Referências gerais a valores e inferência de lifetimes
ainda não estão disponíveis.

## 34. Executáveis e WASI

`axion native arquivo.ax funcao executavel` vincula um executável Linux
para uma entrada sem parâmetros. A compilação direta aceita retorno u64, i64
ou bool. O runtime incorporado aceita outros tipos. O comando não sobrescreve
o destino. O byte inferior do retorno inteiro é o
código de saída para retornos inteiros. O backend Cranelift atende o subconjunto numérico e o
backend C acrescenta funções escalares, strings, contratos, console,
argumentos, ambiente, arquivos, JSON e banco JSON persistente. JSON requer
`libjson-c.so.5` no sistema de compilação e execução. O banco nativo usa o
formato JSON do runtime e um arquivo de bloqueio próprio. Escritas
concorrentes com outros runtimes não são coordenadas por esse bloqueio.
Quando a compilação direta não cobre a função, o comando gera um executável
`embedded-runtime` com o runtime incorporado. Esse caminho executa a função
selecionada sem precisar dos fontes ou de uma instalação do AXION. A saída da CLI
identifica o backend. Para retornos compostos, o resultado é emitido em JSON.

`axion wasi arquivo.ax funcao saida.wasm` gera um comando WASI Preview 1
com exports `_start` e `memory`. A função de entrada não recebe parâmetros
e retorna u64, i64 ou bool. O valor convertido para i32 é passado a
`proc_exit`. Além de operações escalares, o comando aceita strings,
concatenação, comprimento Unicode, conversão de u64, console, argumentos
e consulta ao ambiente. O backend usa memória linear limitada a 16 MiB.
Arquivos de texto suportam `fs_read`, `fs_write`, `fs_exists` e `fs_delete`
com caminhos relativos ao primeiro diretório preaberto (descritor 3). JSON, rede
e coleções ainda não são suportados em WASI. O arquivo de destino deve ser novo.

## 35. Arquitetura de dados

CBOR é o formato binário padrão recomendado para novos fluxos internos.
O modelo interoperável é JSON. Os builtins puros `json_to_cbor`,
`cbor_to_json`, `schema_validate`, `schema_info`, `schema_encode`,
`schema_decode`, `schema_migrate`, `compact_encode`, `compact_decode`,
`compact_encode_batch` e `compact_decode_batch` retornam `(result T json)`.
O erro contém `code`, `message` e `span`. Os builtins anteriores
`cbor_encode` e `cbor_decode` permanecem disponíveis.

Esquemas JSON declaram `name`, `version` e `fields`. Cada campo declara
`name`, `type` e opcionalmente `optional`. Tipos incluem `str`, `bool`,
`u64`, `i64`, `f64`, `bytes`, listas e estruturas aninhadas. O texto
compacto usa o prefixo `Nome@versão#fingerprint:` e campos na ordem do esquema.
O envelope CBOR tipado é `[nome, versão, fingerprint, mapa]`, com posições
de campos como chaves inteiras e bytes nativos para o tipo `bytes`.
O fingerprint BLAKE3 cobre o esquema normalizado e sua ordem de campos.
Os decodificadores rejeitam esquemas incompatíveis. Dados antigos sem
fingerprint exigem conversão explícita com o esquema original confiável.
A migração entre versões preserva valores e rejeita mudanças de tipo.
O parser JSON rejeita chaves duplicadas. O documento
[Dados no AXION](https://github.com/build-source/axion/blob/main/docs/AXION_DATA.pt-BR.md) descreve escapes, limites, migração,
comandos e medições. MCP permanece JSON-RPC. O crate axion-data oferece
`CompiledSchema` reutilizável e `CborSequenceReader` para sequências RFC 8742.
