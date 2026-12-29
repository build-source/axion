# Especificação Oficial da Linguagem AXION (v0.5)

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
              | '(' ('struct' | 'affine_struct') IDENT field+ ')'
              | '(' ('enum' | 'affine_enum') IDENT variant+ ')'
              | '(' ('generic_struct' | 'generic_enum') IDENT type_params member+ ')'
              | '(' 'instantiate' IDENT type_args IDENT ')'
field       ::= '(' IDENT type ')'
variant     ::= '(' IDENT type? ')'
member      ::= '(' IDENT type? ')'
type_params ::= '(' 'types' IDENT+ ')'
type_args   ::= '(' 'types' type+ ')'
trait_decl  ::= '(' 'trait' IDENT (associated_decl | method_decl)+ ')'
associated_decl ::= '(' 'assoc' IDENT ')'
method_decl ::= '(' IDENT type_args type ')'
impl_decl   ::= '(' 'impl' IDENT type (associated_impl | method_impl)+ ')'
associated_impl ::= '(' 'assoc' IDENT type ')'
method_impl ::= '(' IDENT IDENT ')'
const_decl  ::= '(' 'const' IDENT expr ')'
macro_decl  ::= '(' 'macro' IDENT '(' 'params' IDENT* ')' expr ')'
generic_decl ::= '(' 'generic' type_params bounds? fn_decl ')'
bounds      ::= '(' 'bounds' ('(' IDENT IDENT ')')+ ')'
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
              | '(' 'assoc' IDENT ')' | '(' 'project' IDENT type IDENT ')'
              | '(' ('list' | 'map' | 'option' | 'task' | 'channel' | 'cell' | 'box' | 'iter') type ')'
              | '(' 'dyn' IDENT associated_impl* ')'
              | '(' 'result' type type ')'
              | '(' 'tuple' type+ ')'
              | '(' 'fn_type' type_args type ')'  (* zero parameters also allowed *)
              | '(' 'vec' scalar UINT32 ')'
              | '(' 'slice' scalar IDENT ')'
              | '(' 'mat' scalar IDENT IDENT ')'
              | '(' 'ptr' '(' 'reg' IDENT ')' perm '(' 'align' UINT32 ')' type ')'
              | '(' 'ref' '(' 'reg' IDENT ')' '(' ('ro' | 'rw') ')' type ')'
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

Inteiros decimais de 0 a 18446744073709551615 são aceitos. Valores acima do máximo de 64 bits com sinal têm tipo `u64` e exigem conversão explícita para outro tipo inteiro. Literais negativos precisam caber em `i64`. Valores fora da faixa geram E0003.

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

O modo `QF_BV` usa bitvectors de 64 bits. O modo `QF_LIA` usa inteiros limitados e operações de redução modular para representar a mesma aritmética. Multiplicação em `QF_LIA` exige um operando literal. `mod` exige divisor positivo e usa resto com sinal para `i64`. Divisores dinâmicos são verificados em execução. Ambos os modos de verificação e os contratos aceitam divisores dinâmicos quando a positividade pode ser demonstrada sob as guardas aplicáveis. QF_LIA usa casos finitos para faixas pequenas ou uma codificação binária de largura fixa com operações lineares. Provas complexas podem atingir o timeout do solver e falhar na verificação.

O verificador deriva da própria estrutura do laço que o índice é maior ou igual ao início. Para passos literais, também deriva que a distância até o início é múltipla do passo. Em `QF_BV` esse segundo fato é usado somente quando o passo é potência de dois. O invariante é opcional.

Cada `load`, `load_proved`, `vload_proved` e `store` gera a obrigação `memory_bounds`, que exige todos os elementos acessados dentro do comprimento da slice. Em uma matriz a obrigação tem um limite para cada índice. Cada chamada gera a obrigação `call_precondition` com os argumentos substituídos na pré-condição da função chamada. O resultado de uma chamada é arbitrário.

Uma slice é modelada por endereço e comprimento. As condições verificadas pela ABI nativa na entrada são hipóteses e incluem alinhamento, ausência de overflow do intervalo e separação de slices `rw`. `(disjoint r s)` significa que os intervalos em bytes não se sobrepõem ou que um deles é vazio.

Em `reduce`, cada termo é verificado para um índice arbitrário do intervalo e a soma é um valor arbitrário.

Leituras escalares em slices ou matrizes de entrada imutáveis são relacionadas quando endereço, dimensões e índices coincidem. O verificador retém as primeiras 64 leituras para esse fim. Até 64 escritas recentes no mesmo slice são relacionadas às leituras posteriores em um bloco linear. Chamadas e desvios descartam esse histórico. Os demais conteúdos de slices graváveis permanecem arbitrários na prova. QF_BV modela splats, leituras vetoriais, multiplicação e soma fundidas e as duas ordens de redução. QF_LIA também modela faixas inteiras, leituras e reduções vetoriais. A aritmética vetorial de ponto flutuante em QF_LIA permanece conservadora. Comparações escalares f32/f64 seguem a ordenação IEEE-754, incluindo NaNs e zeros com sinal. Em QF_BV, add, sub, mul, div, sqrt e fma escalares seguem o arredondamento IEEE-754. Os bits de payload de NaN permanecem arbitrários. QF_BV também modela conversões numéricas, incluindo truncamento saturado de float para inteiro. Aritmética e conversões de float em QF_LIA permanecem conservadoras. Caixas acíclicas são modeladas pelo conteúdo. Tipos recursivos continuam sem suporte. Contratos podem usar operações escalares de ponto flutuante modeladas. Presença e tamanho de coleções podem ser modelados, e leituras e chamadas não suportadas são rejeitadas. Uma aprovação garante os contratos modelados, os laços e os limites de memória, e não a correção numérica da aritmética de ponto flutuante.

Tipos e operações fora desse subconjunto geram diagnóstico de recurso não suportado (por exemplo, regras de domínio puras sobre `u64`/`i64`/`bool` são verificadas diretamente enquanto handlers de `io`/`json`/`str`/`http` são validados por `axion-typeck` e testes executáveis). Valores `struct`/`affine_struct` e `Type::Tuple` escalares achatados (`RefStep::Field | TupleIndex`, `Shape::Tuple`, `Value::Tuple` cobrindo tuplas de 1 elemento, múltiplos elementos, aninhadas e layouts struct↔tupla; tuplas vazias rejeitadas com `E3002`; `new`, `field`, `with`, `move`, `select`, `post`, contraexemplos e `scalar_leaves` em `prove_while_progress`) são codificados sem `declare-datatype` e verificam em `QF_BV` e `QF_LIA`. `axion-verify` suporta parâmetros `Type::Ref` locais e interprocedurais (`ro`/`rw`, escalares, structs escalares achatadas e tuplas de layout fixo; raízes sintéticas `@ref:{name}`, semântica de snapshot de entrada `post_env`+`post_refs` para `(deref r)` em `post`, argumentos de chamada da esquerda para a direita, disjunção defensiva `ref_paths_overlap` `E3002`, `f.pre` checado com `refs`/`call_regions` trocados, `f.post` assumido contra o ambiente pré-chamada preservando `Ro` e campos irmãos ao aplicar havoc conservador em `Rw` via `fn_may_mutate_rw_param` transitivo, chamadas `void` de usuário em `Stmt::Do`/`(let _ void ...)`, múltiplos descartes `(let _ T ...)` sem sombreamento, `assigned()`/`assigned_expr` recursivo no alvo de `deref_set` e em args `Rw` em laços/ramos/expressões, `resolve_ref_root(module, ...)`, `invalidate_synth_refs` compatível com NLL e fatos de caminho protegidos nos ramos de `If`). `axion-verify` também suporta funções que retornam `Type::Ref` (`ro`/`rw`) com `supported_return_type`, `ReturnExpect`, `@ref:param` de entrada vs `@ref:result` de retorno em `post`, `RefReturnSummary { Exact, Origins }`, `infer_ref_return_summary` (profundidade 128 + guarda de ciclo; origens `Rw` condicionais aceitam escritas condicionadas e atualização conservadora após chamadas. Todas as origens possíveis permanecem emprestadas. Aliases afetados por uma escrita são invalidados), `resolve_ref_alias_mut`, `hint_ref_shape` e `Verifier::call_ref`, enquanto rejeita retornos de ref local/composta/`Frac`/aninhada/recursiva de cauda, chamadas retornando ref em contratos, `Permission::Frac`, referências aninhadas, `Enum`/`Option`/`Result`/`match`/`try_let`, chamadas `rw`-ref em `and`/`or` `args[1..]` ou `while.cond` e impls `Drop` impuras ou não escalares com `E3002`. Pré-condições de `Drop` geram obrigações nos pontos de descarte (fail-closed). A codificação achatada de enums (sem `declare-datatype`, compatível com `QF_BV` e `QF_LIA`) suporta `Option` (`0=Some, 1=None`), `Result` (`0=Ok, 1=Err`) e `Enum` nomeado (`0..n-1`) via `EnumKind { Option, Result, Named(String) }`, `Shape::Enum` e `Value::Enum`, rejeitando enums vazios e nomes de variante duplicados (`E3002`). `tag_variants` fornece nomes legíveis de variantes nos contraexemplos, `default_value` preenche slots inativos, `eq_constraints` condicionais (`(=> (= ta i) ...)`) evitam que payloads inativos restrinjam excessivamente `break`/`merge_loop_exits`, e `prove_while_progress` achata `scalar_leaves` de enums. Construtores (`some`/`none`/`ok`/`err`/`variant`), `hint_shape_in` (vínculos virtuais de payload de braço para `Option<i64>`), `parse_match_arms` exaustivo ordenado canonicamente por `vidx`, `eval_match_value` (modos contrato e instrução com `slices`/`refs` salvos/restaurados, `merge_if_value` N-vias, `invalidate_synth_refs`, fatos de caminho protegidos por ramo), `eval_void_expr`/`eval_match_void` (`Stmt::Do` e `let _ void`), e `assigned_expr`/`expr_has_rw_ref_call`/`expr_mutates` cobrem `match` e `deref_set` (`infer_ref_return_summary::walk_stmts` rejeita `TryLet`). `Stmt::TryLet` verifica `self.function.post` no ramo `Err` (`result` usa `ret_ok_shape`) e vincula `ok_payload` no ramo `Ok`. Structs e enums `Drop` puras e sem pré-condição (`TypeDecl::Struct`/`TypeDecl::Enum` passando em `shape_of_type`, `drop(self: T) -> void` válido, `eff (pure)`, `pre == None`) são aceitas com arestas implícitas `Drop` adicionadas a `recursive_components` (`collect_drop_fns_for_type` recursivo em `Type::Tuple`/`Option`/`Result`/`Enum`, e `stmt_drops` percorrendo construtores e escrutínios/braços de `match` para detecção de ciclos `E3008`); campos `Drop` não suportados continuam rejeitados com `E3002`. O verificador também verifica pré-condições de destrutores suportados e modela efeitos de I/O conservadoramente. Um resultado desconhecido do solver ou uma falha de execução impede a aprovação.

## 7. Tipos, regiões e empréstimos lexicais

O verificador resolve operações escalares, vetoriais e chamadas puras por assinatura. Nomes reservados para operações internas são rejeitados. Ciclos diretos de chamadas são aceitos com limites de profundidade para chamadas não finais. Chamadas por traits dinâmicas têm profundidade limitada. Ciclos por valores de função, tarefas, chamadas assíncronas e destruição implícita usam limites de execução. Chamadas aceitam argumentos de valor (escalares, `str`, `json`, `(list T)`, `(map T)`) e ponteiros `ro` ou `rw` para slices ou matrizes, com retorno de valor. O argumento ponteiro deve ser uma variável disponível, com permissão compatível, alinhamento suficiente e dimensões correspondentes aos argumentos de comprimento. Para passar um proprietário `rw` a um parâmetro `ro`, crie antes um empréstimo `borrow_ro`. Argumentos exclusivos não podem ter empréstimos ativos nem compartilhar região com outro argumento ponteiro da chamada. A ABI verifica sobreposição dos intervalos exclusivos na entrada da função. As pré-condições de chamadas devem ser verificadas na execução ou provadas antes de eliminar a checagem.

Um ponteiro pode ser transferido com `(let q <tipo> (move p))`. Após a transferência, `p` fica indisponível. Um empréstimo usa `(borrow_ro p)` ou `(borrow_rw p)` na inicialização de uma variável de tipo ponteiro. O tipo de destino preserva região, alinhamento e tipo do elemento. Empréstimos somente leitura podem coexistir. Um empréstimo exclusivo exige permissão `rw` e bloqueia o acesso pelo proprietário. Um proprietário com empréstimos compartilhados não pode ser escrito ou transferido. Empréstimos locais não podem ser movidos. Reempréstimos com permissões compatíveis são permitidos. O empréstimo original permanece ativo até o encerramento dos descendentes, e um reempréstimo exclusivo bloqueia o acesso pelo original. Funções puras podem retornar visões de parâmetros nas condições da seção 33. O empréstimo termina após a última instrução do bloco de declaração que o menciona (com liberação NLL sensível a ramos em `if`/`else`) ou no encerramento explícito quando permitido. Menções em laços mantêm o empréstimo até o fim do laço envolvente. Movimentos de valores criados na própria iteração são permitidos. Movimentos de valores capturados pelo laço e reatribuição de ponteiros são rejeitados conservadoramente.

Para parâmetros e vínculos de valor, `(move x)` funciona em posições de
expressão arbitrárias (chamadas aninhadas, builtins, construtores, closures,
`try_let`, braços de `match` e condições) com checagem de linearidade da
esquerda para a direita. Um vínculo movido pode ser reinicializado com `set`,
incluindo reinicialização definida sensível a ramos em `if`; a leitura antes da
reinicialização é rejeitada. Caminhos sem fallthrough de `break`/`continue` e
movimentos em `return` dentro de laços são rastreados explicitamente. Cópias
implícitas de valor continuam permitidas para tipos de valor gerais por
compatibilidade retroativa; tipos nominais opt-in non-`Copy` (`affine_struct` /
`affine_enum`) e tipos com `Drop` são move-only conforme a seção 15.

Empréstimos de valor e lifetimes interprocedurais usam
`(ref (reg <lt>) (ro|rw) <tipo>)`. `Permission::Frac`, `Type::Void`, `Slice` e
`Mat` como tipo interno são rejeitados com `E2007`, e `Type::Ref` é proibido em
contêineres, agregados, tipos nominais e closures (`E2007`). Os builtins
suportados são `(ref_ro <place>)`, `(ref_rw <place>)`, `(deref <ref>)`,
`(deref_set <rw_ref> <val>)`, `(ref_field <ref> <field>)` e
`(ref_tuple_get <ref> <idx>)`; o encerramento explícito reutiliza
`(do (end_borrow r))`. Os empréstimos de `Type::Ref` são sensíveis a caminho
(`FieldStep` rastreados no multiconjunto `active_loans`): empréstimos disjuntos
por campo e tupla (como `(ref_rw (field p x))` e `(ref_rw (field p y))`,
aninhados `r.origin.x` / `r.origin.y`, `tuple_get` disjunto, reempréstimos
disjuntos `ref_field` a partir de `rp: (ref (reg a) (rw) Point)` e passagem de
duas referências `rw` disjuntas para um auxiliar de 2 argumentos como `swap`)
são aceitos, e ler um campo irmão disjunto enquanto outro campo está emprestado
com `ref_rw` é permitido. Caminhos com prefixo sobreposto (`p` vs `p.x`, `p.x`
duplicado, `(deref rp)`/`(deref_set rp ...)` enquanto `rp.x` está emprestado,
`set p` ou mover um campo emprestado) falham com `E2010`. A inferência NLL nas
fronteiras de instrução e a liberação de empréstimos sensível a ramos
(`if`/`else`) tratam empréstimos por caminho automaticamente. Referências `ro`
são `Copy`; referências `rw` são move-only (podendo ser reemprestadas via
`ref_ro`/`ref_rw`). Conflitos de empréstimo e uso após movimento falham com
`E2010`. Funções que retornam `(ref (reg L) ...)` devem derivar a referência
exclusivamente de parâmetros de entrada `(ref (reg L) ...)`: retornar referência
local pendente ou `rw` de múltiplas origens falha com `E2010`, enquanto um
retorno `ro` mantém todas as origens emprestadas no chamador até o fim da
referência retornada. No interpretador, `Type::Ref` usa `Arc<RwLock<Value>>`
(`Send + Sync`) com isolamento por snapshot profundo em `post_env`. C nativo
(GC gerenciado e `--no-gc`) rebaixa `Type::Ref` e todos os builtins de
referência usando `AxRef` seguro sob strict aliasing (`typedef void *AxRef;`,
leituras/escritas com `memcpy`), descompartilhamento COW preguiçoso por caminho
(`AxRecord.shared` + `ax_unshare_k{id}` preservando empréstimos disjuntos e
isolando cópias de valor), enraizamento `AX_ROOT` de ponteiros interiores no GC
gerenciado, marcação em `ax_scope_sweep` sob `--no-gc` para
`*r`/`rw_ref_params`/referências externas mutadas em laço/`Stmt::Reduce`,
`Drop` na sobrescrita por `deref_set` (novo valor escrito antes de destruir o
antigo) e isolamento por snapshot em `post`. Tipos `TypeDecl::Struct`
acíclicos, sem `Drop`, com campos escalares ou structs inline e tamanho com
padding C `<= 24` bytes são armazenados sem caixa inline em `AxCell.raw[3]`
(`sizeof(AxCell) == 24` em 64 bits, `typedef struct { ... } AxStruct_{id};` com
`_Static_assert`, `uint8_t _empty;` para structs de 0 campos e
`ax_pack_s{id}`/`ax_unpack_s{id}` topológicos via `memcpy`), com
`needs_mark = false`, `is_record = false`, zero
`AX_ROOT`/`AxRecord.shared`/`ax_unshare_k` e referências diretas `&local_slot` /
`offsetof`. O Cranelift rebaixa `Type::Ref` em funções não-entrada (`Ro|Rw`,
escalares, `qualify_struct` e `qualify_tuple` de layout fixo, `type_words = 1`,
args/retorno extra em `dyn_call` e `ref_tuple_get` com `E5006` para índice
inválido/fora dos limites), WASI rebaixa `Type::Ref` (`Ro|Rw` em
`wasi_supported_type_inner`, incluindo `ref_tuple_get`, com
`wasi_records::clone_record()` e clonagem profunda dirigida por tipo em 5
fronteiras; WASM não-WASI e funções de entrada WASI seguem rejeitando
`Type::Ref`) e `axion-verify` suporta `Type::Tuple`, `ref_tuple_get`,
parâmetros `Type::Ref` locais e interprocedurais, funções que retornam
`Type::Ref` (`ro`/`rw`, `RefReturnSummary { Exact, Origins }`,
`fn_may_mutate_rw_param` conservador, `@ref:param` de entrada vs `@ref:result`
de retorno em `post`), ADTs achatados `Option`/`Result`/`Enum`, `match`,
`Stmt::TryLet` e structs e enums `Drop` suportados recursivos em
`Type::Tuple`/`Option`/`Result`/`Enum` para `E3008` (tuplas vazias, enums
vazios, nomes de variante duplicados, retornos de ref
local/composta/`Frac`/aninhada/recursiva de cauda, origens `Rw` não suportadas,
chamadas retornando ref em contratos e campos `Drop` não suportados seguem rejeitados com `E3002`).

Handles de tarefa `(task T)` são valores afins move-only: `task_await` consome
o handle, enquanto `task_cancel` apenas observa sem consumir (portanto
`(do (task_cancel job)) (return (task_await job))` é válido). Copiar
implicitamente um handle `(task T)` é rejeitado com `E2010`, enquanto descartar
um handle não aguardado continua válido conforme a seção 17. `Future`,
`Channel`, `Cell` e `AtomicU64` mantêm sua semântica atual.

Movimentos parciais por campo são suportados via `(move (field x a))` e
`(move (tuple_get t 0))`, incluindo caminhos aninhados. Após mover um campo ou
elemento, os campos irmãos não movidos permanecem legíveis, enquanto ler um
valor movido ou parcialmente movido ou mover o mesmo caminho novamente é
rejeitado com `E2010`. `(with x f new_val)` reconstrói uma struct quando apenas
o campo `f` foi movido, e `set` reinicializa integralmente um vínculo movido
ou parcialmente movido (com junção por união em ramos/`match`). O valor antigo de um campo destrutível é descartado após avaliar a substituição. Um campo movido não mantém obrigação de destruição.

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
- `(mod a b)` calcula o resto inteiro com divisor positivo (`u64` ou `i64`).
- `(fma a b c)` calcula `a * b + c` com um único arredondamento.
- `(div a b)` calcula o quociente de ponto flutuante.
- `(sqrt a)` calcula a raiz quadrada.

`fma`, `div` e `sqrt` seguem a norma IEEE 754 e aceitam somente `f32` ou `f64`, com o mesmo tipo em todos os operandos. A divisão de ponto flutuante por zero resulta em infinito ou NaN e a raiz de um número negativo resulta em NaN. Em hosts x86_64 com detecção em tempo de execução de `fma`, tanto `axion-cranelift` (`fma_f32`/`fma_f64`) quanto `axion-runtime` (`fma_f32_hw`/`fma_f64_hw`) usam os intrínsecos de hardware `_mm_fmadd_ss`/`_mm_fmadd_sd` para garantir arredondamento único mesmo em builds de depuração não otimizados (evitando o erro de arredondamento de `fma`/`fmaf` no MinGW-w64).

### Comparação, seleção e conversões

- `(eq a b)` e `(ne a b)` aceitam valores do mesmo tipo: numéricos, `bool`, `str` ou `json`.
- `(select condição a b)` avalia os três operandos e retorna `a` quando a condição é verdadeira, ou `b` caso contrário. As alternativas têm o mesmo tipo comparável por igualdade: numérico, `bool`, `str` ou `json`.
- `(min a b)` e `(max a b)` recebem escalares numéricos do mesmo tipo. Usam comparação estrita e escolhem o segundo operando quando a comparação é falsa, inclusive em empates e comparações com NaN.
- `(abs a)` preserva o tipo. Para `u64` é a identidade. Para `i64`, o mínimo representável permanece igual por wraparound. Para floats, remove o sinal.
- `(cast tipo valor)` converte entre `u64`, `i64`, `f32` e `f64`. Entre inteiros de 64 bits preserva os bits. Conversões de float para inteiro truncam em direção a zero e saturam nos limites do destino, com NaN convertido em zero. Conversões para float seguem a precisão do destino.

O verificador SMT modela conversões entre inteiros exatamente. QF_BV modela conversões de ponto flutuante com arredondamento para o mais próximo, desempate para o par, ou truncamento saturado em direção a zero. NaN converte para zero em destinos inteiros. QF_LIA trata conversões de float como arbitrárias no corpo e as rejeita em contratos.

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
| Matemática e comparação | `add`, `sub`, `mul`, `idiv(a,b)->u64\|i64`, `mod(a,b)->u64\|i64`, `eq`, `ne`, `lt`, `le`, `gt`, `ge`, `and`, `or`, `not`, `select(c,a,b)`, `min`, `max`, `abs`, `cast(ty,x)`, `fma`, `div`, `sqrt` |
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
Use `(infer identity valor)` para especializar a partir de identificadores tipados. O compilador reutiliza especializações iguais e aceita até 256 instâncias inferidas por arquivo. Cada instância aceita até 4.096 nós de tipo e profundidade 64. Os argumentos devem determinar todos os parâmetros de tipo. Primeiro associe literais e expressões a variáveis tipadas. Parâmetros constantes e tipos genéricos recursivos ainda não são suportados.
Declarações genéricas são locais ao arquivo.

Traits descrevem métodos puros. `(trait Described (describe (types Self) str))`
e `(impl Described Event (describe describe_event))` permitem
`(dispatch Described Event describe event)`. A implementação aponta para uma
função com assinatura compatível. O despacho é resolvido na análise da fonte.
Objetos de trait também estão disponíveis na seção 21.

Traits podem declarar tipos associados com `(assoc Item)`. A implementação
define o tipo com `(assoc Item u64)`. Em métodos da trait, `(assoc Item)`
representa o tipo da implementação. Use `(project Source Counter Item)`
para referenciá-lo em uma assinatura concreta.

Uma função genérica pode declarar `(generic (types T) (bounds (T Source)) (fn ...))`.
Cada especialização explícita ou inferida exige a implementação da trait.
No corpo genérico, `(dispatch Source T read value)` é resolvido durante
a especialização. `(project Source T Item)` também funciona em tipos
da função genérica. Objetos dinâmicos de trait com vínculos explícitos
`(assoc Item Type)` são descritos na seção 21.

`(tuple u64 str)` é construído com `(tuple 1 "a")` e acessado por
`(tuple_get pair 0)`, com índice literal. Inteiros estreitos são tipos de
valor do interpretador, com aritmética modular na largura declarada.
Use `(cast i32 x)` para conversão explícita. O suporte nativo e SMT desses
tipos ainda é limitado.

Tipos nominais opt-in non-`Copy` são declarados com
`(affine_struct Nome (f T) ...)` e `(affine_enum Nome (V T?) ...)`, marcando-os
como move-only (`affine: bool`, incluído no hash de tipo apenas quando `true`
para estabilidade de hash). `struct`, `enum`, `str`, `list` e `map` existentes
permanecem copiáveis por padrão para preservar compatibilidade com a `stdlib`.
A checagem recursiva `is_non_copy` com guarda contra ciclos propaga-se por
`Struct`, `Enum`, `Tuple`, `Option`, `Result`, `List`, `Map` e `Boxed`; cópia
implícita de valor non-`Copy` falha com `E2010` (exigindo `(move x)` ou
`ref_ro`/`ref_rw`). Elementos non-`Copy` são proibidos em `list`, `map`, `box`,
`cell` e `channel`. `dyn_new` também aceita tipos nominais com `Drop` direto ou aninhado. Objetos de trait cujo valor concreto possui `Drop` são move-only.

A trait embutida `Drop` define a assinatura de destrutor
`(drop (types Self) void)` e é implementada via
`(impl Drop MeuTipo (drop meu_drop_fn))`. `Drop` é restrita a tipos nominais
`Struct`/`Enum` e única por tipo (`E2020`). Todo tipo `Drop` é automaticamente
non-`Copy`. Funções destrutoras podem declarar `(eff (pure))` ou `(eff (io))`;
qualquer função que possua ou descarte um tipo `Drop` (direta ou
transitivamente) deve declarar todos os efeitos não-`pure` do seu destrutor
(`E2001`). Movimentos parciais para fora de tipos `Drop` são rejeitados
(`E2010`, análogo ao `E0509` de Rust). Arestas implícitas de destrutor entram na análise de recursão e são limitadas em execução. Dentro de `meu_drop_fn(self: T)`, `self` não
reinvoca o próprio destrutor (apenas seus campos com `Drop` são destruídos na
saída). A execução ocorre em ordem LIFO determinística em saída de bloco,
`return`, `Err` de `try_let`, `break`/`continue`, sobrescrita por `set`/`deref_set` (RHS/novo valor escrito
antes de destruir o valor antigo), descarte em `_`/`do`, saída de braço
de `match` e chamadas de cauda no interpretador (`axion-runtime`),
em C nativo (GC gerenciado e `--no-gc`, permitindo impls `Drop` determinísticas
válidas) e em WASI Preview 1 (auxiliares transitivos
`(drop_fn_idx, drop_fields_fn_idx)` e `drop_scopes` LIFO; WASM não-WASI aceita
`Drop` puro em layouts fixos com movimentos restritos). Campos e itens são destruídos em ordem reversa de
declaração. `axion-verify` aceita structs e enums `Drop` com campos suportados (`validate_drop_impls` permitindo `TypeDecl::Enum`,
`collect_drop_fns_for_type` recursivo em `Type::Tuple`/`Option`/`Result`/`Enum`,
`stmt_drops` percorrendo construtores e escrutínios/braços de `match`, arestas
implícitas `Drop` para detecção de ciclos `E3008`). O corpo do destrutor é verificado independentemente e sua pré-condição gera obrigações nos pontos de descarte. Efeitos e campos não suportados são rejeitados com `E3002`. No Cranelift,
`collect_drop_impls` substitui `collect_drop_types` e destrutores `Drop` puros
executam em ordem LIFO determinística (`DropFlagTree`, `DropEntry`,
`drop_scopes`, `LoopTarget.scope_depth`, `emit_drop_raw_words` em ordem reversa
de campos/elementos com despacho por tag e propagação imediata de status não
zero) em todos os 12 pontos de descarte incluindo `let _` repetido, `Err` de
`TryLet`, `Set` RHS-primeiro e auto-movimento, `deref_set`, `Stmt::Do`,
`Return`, `If`, `While`/`Loop`/`Break`/`Continue`, escopos de braço de `match` e
`select` em CFG preguiçoso; o Cranelift continua rejeitando `Drop` `(eff (io))`
(`validate`) e `type_has_drop` em `resolve_dyn_new`/`used_impls` com `E5002`, e limita chamadas recursivas em caminhos de destruição com `E5015` ao atingir o limite. `JitCache` (`cache_metadata.rs`) coleta
nomes de destrutores `Drop` de `params` (pulando o drop de topo do param 0 de
seu próprio `Drop::drop`), `ret`, `Let`/`TryLet` e `new`/`variant` para que
editar um corpo `Drop::drop` invalide entradas `CompiledFunction` em cache.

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
verificável. O backend C verifica pós-condições em execução. A cobertura do Cranelift depende do subconjunto compilado. O Cranelift admite snapshots observacionais de valores de layout fixo com `Drop`, sem destruir as cópias usadas nos contratos. Chamadas recursivas diretas ou mútuas em posição de retorno usam um trampoline.
Chamadas recursivas diretas não finais e com pós-condições são permitidas. A profundidade de chamadas não finais é limitada em execução. Chamadas assíncronas preguiçosas e destruição implícita podem participar de ciclos com profundidade limitada em execução. Valores de função e tarefas iniciadas também podem participar de ciclos, com limites de profundidade e de tarefas.
A análise de ciclos de recursão rastreia chamadas via `dyn_call`
(pelos alvos implementadores resolvidos em `dyn_call_targets`) e builtins de
retorno não final (`parallel_map`, `task_spawn_io`, `async`, `fnref` e
`capture`); `dyn_new` não cria arestas de recursão. A verificação de movimentos
e empréstimos rastreia entradas de laços `while` antes da avaliação da condição,
reverifica a raiz alvo após avaliar a expressão de valor no caminho rápido de
movimento parcial de `with` e propaga o modo de movimento por `resolve_ptr_arg`.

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
Handles de tarefa `(task T)` são valores afins move-only: `(task_await job)`
consome o handle (marcando-o como movido, de modo que só pode ser aguardado uma
vez por tarefa), e `(task_cancel job)` solicita cancelamento cooperativo
observando o handle sem consumi-lo (portanto `(do (task_cancel job)) (return (task_await job))`
é válido). Copiar implicitamente um handle `(task T)` é rejeitado com `E2010`. Handles podem ser
movidos por parâmetros, resultados de funções e atribuições entre blocos.
Não podem ser copiados implicitamente nem armazenados em coleções.
Descartar um handle de tarefa não aguardado continua válido: ao liberar o
último handle, o runtime solicita cancelamento e aguarda a thread. `Future`,
`Channel`, `Cell` e `AtomicU64` permanecem inalterados. Operações
externas bloqueantes podem atrasar a conclusão. Tarefas e futuros compartilham
o orçamento de execução quando o limite de combustível está ativo. Tarefas
limitadas têm no máximo 64 execuções simultâneas por chamada. Futures com `await` usam o executor Tokio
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

`axion sandbox-run arquivo.ax [--read-only caminho ...] [-- args...]` exige
isolamento do sistema operacional. Linux usa namespaces Bubblewrap e montagens
somente para leitura. Windows usa AppContainer sem capacidades de rede e
Job Object. No Windows, o fonte e os arquivos informados são copiados para
um diretório de preparação somente para leitura. Entradas adicionais devem
ser arquivos sob o diretório do fonte ou DLLs colocadas na raiz. Informe as
DLLs necessárias explicitamente. Ambas as plataformas limitam saída, memória
e duração. Linux também limita tempo de CPU. No Windows, ACLs que já concedem
acesso ao pacote ou ao seu SID podem permitir acesso a recursos existentes.
A limpeza após encerramento abrupto do processo hospedeiro é de melhor esforço.
Sistemas sem suporte falham sem execução direta.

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

`(dyn Labelled)` representa um objeto de trait. Para traits com tipos
associados, use `(dyn Trait (assoc Item Type)...)`; os vínculos são
canonizados em ordem ordenada pelo nome do tipo associado na análise sintática,
emissão, hash, igualdade e inferência de tipos. Vínculos duplicados,
desconhecidos, ausentes ou não concretos são rejeitados com `E2020`. Cada
método deve receber `Self` como primeiro parâmetro e não pode usar `Self` nos
demais parâmetros ou no retorno; a verificação de object-safety também
inspeciona vínculos `(dyn ...)` aninhados. As implementações devem apontar para
funções puras. `(dyn_new Labelled Event event)` empacota um valor concreto
(incluindo tipos concretos compostos) e infere os vínculos canônicos de tipos
associados a partir do `impl` correspondente. `(dyn_call object label)`
seleciona a implementação em execução, substituindo tipos associados nos
parâmetros e no tipo de retorno. Argumentos adicionais vêm depois do nome do
método. Assinaturas de métodos de trait são validadas mesmo para traits sem
`impl`s ainda (`validate_trait_type`, incluindo recursão de `Type::Projection`
em `contains_self`, `replace_trait_types` e `associated_items`). `(assoc ...)`
é rejeitado fora de assinaturas de métodos de trait (`E1010`). Nomes de tipo
reservados (`Self`, `bigint`, `atomic_u64`, primitivos escalares/estreitos,
`str` e `json`) não podem ser redeclarados como nomes nominais ou aliases
(`is_reserved_type_name`). Definições de tipo respeitam orçamentos de
aninhamento e nós (`MAX_NESTING = 64`, `MAX_TYPE_NODES = 4096`), a
especialização de funções genéricas impõe orçamentos de tamanho de tipo
(`E1019`) e declarações `specialize` duplicadas ou colisões de nome de
instância são rejeitadas (`E1018`). Objetos de trait executam no interpretador (`axion-runtime`) e no
backend C nativo via `AxDyn` por valor sem caixa
(`{ AxCell value; const AxDynVtable *vtable; }`, encaixotado via `ax_dyn_box`
apenas em `AxCell.p`) e ponteiros de função tipados diretos na vtable
(`typedef void (*AxDynFn)(void);`, passando o payload `AxCell` em 3
registradores `uint64_t` `raw[0..3]` com `AX_ROOT(self)` em `ax_dyn_fn{id}`)
tanto no modo GC gerenciado quanto no modo determinístico `--no-gc` (validados
diferencialmente e com ASan/UBSan). O Cranelift também suporta `struct`s nativas de valor com layout fixo e `Type::Tuple` (`TupleLayout`, `qualify_tuple` para tuplas de 1 elemento, múltiplos elementos, aninhadas e layouts struct↔tupla; tuplas vazias e parâmetros/retornos de entrada rejeitados com `E5002`; detecção de ciclos; `ref_tuple_get` com `E5006` para índice inválido/fora dos limites; `store_to_ref` para `Type::Tuple`), sem
alocação e promovidas a registradores SSA (não recursivas, campos escalares e
structs aninhadas, limite `MAX_STRUCT_WORDS = 64`) em auxiliares e locais que
não são ponto de entrada (`new`, `field`, `with`, `select`, `let`, `set`,
`return`, `move`; funções de entrada mantêm ABI escalar/slice). O Cranelift
também rebaixa ADTs de layout fixo (`Option`, `Result`, `Enum`) via
`TaggedLayout` (`Option`: None=0/Some=1, `Result`: Err=0/Ok=1, `Enum`: 0..n-1;
padrões de bits brutos `I64` / `ScalarType::U64` quando embutidos; palavras de
payload finais zeradas; limite `MAX_STRUCT_WORDS = 64`; enums vazios, ciclos e
ADTs em `is_entry == true` rejeitados com `E5002`), `SlotKind::Tagged`,
`CallValue::Tagged`, `tagged_locals` retidos em todas as saídas de escopo,
`some`/`none`/`ok`/`err`/`variant`, `match` exaustivo em CFG preguiçoso
(retornando Scalar/Struct/Tuple/Tagged/Ref/Dyn/Void; inferência virtual de
vínculos de braço; vínculos emprestados), `Stmt::TryLet` seguro em tamanho
(retorno antecipado `Err` zerado em `self.out`), `select` e projeções `Ref`.
Structs e enums `Drop` puras executam destrutores LIFO determinísticos
(`collect_drop_impls`, `DropFlagTree`, `DropEntry`, `drop_scopes`,
`LoopTarget.scope_depth`, `emit_drop_raw_words`, `select` em CFG preguiçoso);
`Drop` `(eff (io))` segue rejeitado com `E5002`,
e limita chamadas recursivas em caminhos de destruição com `E5015` (`cache_metadata.rs` rastreia dependências
de destrutores `Drop` para que `JitCache` invalide em edições de `Drop::drop`;
`Lower::hint_in` deixa de adivinhar tipos escalares de argumentos para funções
conhecidas). Sobre
essas structs, tuplas e ADTs marcados, o Cranelift rebaixa `dyn Trait` como valor
gordo embutido de largura fixa `1 + K` `(vtable, payload[0..K])` sobre
escalares, structs nativas de valor, tuplas de layout fixo
(`DynConcrete::Tuple`) E ADTs marcados (`DynConcrete::Tagged`,
`K = max(1, max word_count(imp.for_type))`, limite
`MAX_DYN_PAYLOAD_WORDS = 16`, zero ponteiros de pilha, zero alocação no heap,
trampolins emitidos apenas quando `concrete_words < K && extra_words > 0`) em
JIT e AOT `ObjectModule` (`.data.rel.ro`), incluindo traits multimétodo, tipos
associados e propagação de status `pre`/`fuel`; structs não escalares (ex.:
campos `str`) e tipos concretos `str`/`list` recuam de forma limpa para C
nativo. `JitCache` aplica hash sobre `traits`/`impls` e segue
`dyn_new` até métodos e destrutores. Uma posição da vtable despacha destrutores puros diretos no Cranelift e em C nativo. WASM rejeita a construção desses objetos com `E5060`. WASI também rebaixa `dyn Trait` via
`TableSection` (`funcref`) e `call_indirect` (veja a seção 34); WASM não-WASI
e a SSA genérica ainda não fazem rebaixamento de `dyn`. Veja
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

Os auxiliares de `stdlib/src/math.ax` chamados `std_checked_{add,sub,mul,div}_{u64,i64}` retornam `(result T str)`. Eles informam overflow e divisão por zero antes da operação. A divisão com sinal também rejeita o menor inteiro dividido por -1. A aritmética inteira comum mantém o comportamento modular.

## 29. Álgebra linear da biblioteca padrão

`stdlib/src/linalg.ax` oferece produto escalar, soma e escala de vetores,
transposição e multiplicação de matrizes f64 em ordem de linhas. As funções
retornam Result e validam dimensões. Os exemplos usam listas persistentes e
são adequados a matrizes pequenas. Para kernels grandes, consulte o backend
numérico e as matrizes tipadas da seção 10.

## 30. WebAssembly

`axion wasm programa.ax funcao saida.wasm` gera um módulo WebAssembly
validado para a função selecionada. O export tem o mesmo nome da função.
O backend aceita funções escalares puras com pré e pós-condições em tempo de
execução, chamadas diretas, aritmética básica, comparações, if, while, break e
continue. A recursão escalar direta e mútua limita-se a 64 chamadas ativas no WASM e WASI.
O ponto de entrada reinicializa o contador após um trap. Ciclos puros com
valores de layout fixo também são aceitos quando o módulo não contém `Drop`.
Referências e coleções gerenciadas permanecem fora desse caminho.

Árvores finitas de structs, tuplas, opções, resultados e enums escalares usam
o ABI de layout fixo. Valores de várias palavras usam descritores i64 na memória
linear exportada. A exportação `__axion_alloc_words` aloca palavras.
Destrutores puros aninhados são suportados com restrições de movimento e
atualização. A memória limita-se a 16 MiB. Referências, coleções gerenciadas,
objetos de trait e destrutores com I/O permanecem fora desse ABI. Instruções
não suportadas geram E5060.

u64 e i64 usam o tipo WebAssembly i64. Em JavaScript, use BigInt e
`BigInt.asUintN(64, valor)` para interpretar resultados u64. Bool usa i32
com valores 0 e 1. f32 e f64 usam os tipos correspondentes. WASI Preview 1
está disponível pelo comando separado `axion wasi`.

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
execuções assíncronas simultâneas. A espera consome o mesmo orçamento de
combustível da chamada. Contratos, limites e passos de redução exigem
expressões puras. Expressões suspensas cujo tipo não pode ser inferido
ainda retornam E5045.

## 33. Encerramento de empréstimos

`(do (end_borrow q))` encerra um empréstimo local ativo (empréstimo de ponteiro
ou empréstimo de valor `Type::Ref`) no escopo da função.
Após o encerramento, o nome q não pode ser usado e o proprietário recupera
a permissão correspondente. Empréstimos compartilhados múltiplos precisam
ser encerrados individualmente. O verificador rejeita encerramentos
duplicados e encerramentos dentro de ramos ou laços.

Funções puras de visão com `(eff (pure))` ou `(eff (pure) (simd N))` e
pré-condições `(pre ...)` opcionais (pós-condições `(post ...)` continuam
rejeitadas) podem retornar uma visão `borrow_ro` ou `borrow_rw` de um parâmetro
de ponteiro, incluindo retorno direto de aliases de empréstimo locais como
`(return v)`. Os retornos podem derivar de múltiplos parâmetros com a mesma
região, alinhamento e tipo de elemento. Reempréstimos locais e chamadas a
funções puras de visão de região — incluindo chamadas de visão aninhadas
passadas como argumentos de ponteiro — propagam todas as origens possíveis com
checagens recursivas de permissão, origem e disjunção. O chamador mantém todas
as origens possíveis emprestadas até o encerramento da visão. Visões exclusivas
retornadas exigem uma origem única. Ciclos, empréstimos `local = (move p)` e
origens desconhecidas são rejeitados. A inferência de último uso opera nas
fronteiras de instruções do bloco de declaração. O modelo cobre slices e
matrizes. Empréstimos de valor `(ref (reg L) (ro|rw) T)` seguem as regras de
empréstimos disjuntos por caminho e lifetimes interprocedurais da seção 7
(rebaixados no interpretador, em C nativo GC/`--no-gc`, em funções não-entrada
do Cranelift incluindo `ref_tuple_get` e em funções não-entrada WASI;
`axion-verify` suporta `Type::Tuple`, `ref_tuple_get`, parâmetros `Type::Ref`
locais e interprocedurais, funções que retornam `Type::Ref` (`ro`/`rw`,
`RefReturnSummary`), ADTs achatados `Option`/`Result`/`Enum`, `match`,
`Stmt::TryLet` e structs e enums `Drop` suportados recursivos em
`Type::Tuple`/`Option`/`Result`/`Enum` enquanto rejeita tuplas vazias, enums
vazios, nomes de variante duplicados, retornos de ref
local/composta/`Frac`/aninhada/recursiva de cauda, origens `Rw` não suportadas,
chamadas retornando ref em contratos e campos `Drop` não suportados com `E3002`; WASM não-WASI e funções de entrada WASI seguem
rejeitando `Type::Ref`).

O verificador modela construtores JSON primitivos, consultas de tipo e conversões com seus valores padrão. O verificador também modela objetos e arrays conhecidos e limitados, incluindo consultas, comprimento e atualizações com chaves literais. JSON arbitrário permanece conservador. Ele modela igualdade, contagem de caracteres Unicode, concatenação e predicados observados de prefixo, sufixo e substring. Outras transformações de strings permanecem conservadoras. Ele condiciona mutações em operandos de curto-circuito e condições de laço. Para limites inteiros simples, tenta inferir um invariante e o prova antes de usá-lo. A vtable de objetos de trait despacha destrutores diretos ou aninhados, com código de destruição gerado no Cranelift. Também relaciona históricos limitados de escritas em ramos condicionais. A API agregada do Cranelift aceita referências independentes em buffers próprios e retorna cópias validadas.

O `match` que retorna referências aceita projeções diretas. Ramos somente
leitura podem ter múltiplas origens. Ramos mutáveis também podem ter múltiplas origens. O chamador mantém todos os empréstimos possíveis. Chamadas e movimentos nos ramos ainda não são
suportados.

## 34. Executáveis e WASI

`axion native arquivo.ax funcao executavel` vincula um executável Linux
para uma entrada sem parâmetros. A compilação direta aceita retorno u64, i64
ou bool. O runtime incorporado aceita outros tipos. O comando não sobrescreve
o destino. O byte inferior do retorno inteiro é o
código de saída para retornos inteiros. O backend Cranelift atende o subconjunto numérico e o
backend C acrescenta funções escalares, strings, contratos, console,
argumentos, ambiente, arquivos, JSON e banco JSON persistente. C nativo suporta
destrutores determinísticos `Drop` (GC e `--no-gc`) e rebaixa `Type::Ref` (e
todos os builtins de referência) via `AxRef` seguro sob strict aliasing
(`typedef void *AxRef;`, `memcpy`), descompartilhamento COW preguiçoso por
caminho (`AxRecord.shared` + `ax_unshare_k{id}`), enraizamento `AX_ROOT` de
ponteiros interiores no GC, marcação em `ax_scope_sweep` sob `--no-gc`, `Drop`
na sobrescrita por `deref_set` (novo valor escrito antes de destruir o antigo) e
isolamento por snapshot em `post`. Structs acíclicas, sem `Drop`, com campos
escalares/structs inline e tamanho com padding C `<= 24` bytes são armazenadas
sem caixa inline em `AxCell.raw[3]` (`sizeof(AxCell) == 24` em 64 bits,
`AxStruct_{id}` com `ax_pack_s{id}`/`ax_unpack_s{id}`, `owned_lists` usando
`ax_list_owned_cells_new()` `owned == 2` para elementos de struct inline). Instâncias `AxMap` com propriedade (`v->owned != 0`, cobrindo `owned == 1` e `owned == 2`) mantêm índice hash FNV-1a de endereçamento aberto O(1) (`hcap`, `tombs`, `index`, `hashes`, `sorted`) com heapsort in-place determinístico e preguiçoso (`ax_map_sort_owned`) chamado em `ax_map_keys`/`ax_map_copy`/`ax_map_set`/`ax_map_del` (preservando a invariante ordenada e a busca binária intacta em `owned == 0`), e atualizações exclusivas de `owned_maps` usam RMW de busca única (`ax_map_get_mut`). `AxDyn` é um tipo por valor sem caixa (`{ AxCell value; const AxDynVtable *vtable; }`, encaixotado via `ax_dyn_box` apenas dentro de `AxCell.p`, com `ax_dyn_ptr_mark` para pontos de marcação) cuja vtable usa ponteiros de função tipados diretos (`typedef void (*AxDynFn)(void);`, `ax_dyn_call` morto removido) passando o payload `AxCell` em 3 registradores `uint64_t` (`raw[0..3]`) com `AX_ROOT(self)` em `ax_dyn_fn{id}`. Sob
`--no-gc`, `AX_ROOT` vira no-op, incrementos de `ax_since_gc` e 4 blocos
manuais de limpeza `AxRoot` em `collections.c` são omitidos sob
`AX_DETERMINISTIC`, um caminho rápido `if (!ax_scope_is_empty(ax_frame))`
protege `ax_next_mark_epoch` + `ax_mark_k*` + `ax_scope_sweep` e funções folha
determinísticas sem alocações/chamadas omitem `ax_scope_mark`/`ax_scope_rewind`.
`runtime.c` protege `<unistd.h>` sob `#ifdef _WIN32` (`<io.h>` +
`#define unlink _unlink`) e substitui `snprintf` em `ax_u64`/`ax_i64` por um
formatador rápido em base 10 seguro para `INT64_MIN` e primitivas de threads
com namespace Axion sob `#ifdef AX_THREADS` (shim Win32 usando `SRWLOCK`,
`CONDITION_VARIABLE`, `SleepConditionVariableSRW`, `GetTickCount64()`,
`_beginthreadex`, `WaitForSingleObject`/`CloseHandle` e `Sleep`, mais wrappers
inline POSIX em `#else`; `runtime.c`, `tasks.c`, `shared.c`, `collections.c` e
`json.c` não chamam mais `pthread_*`/`clock_gettime`/`nanosleep`/`ETIMEDOUT`
fora do bloco `#else` de `runtime.c`), marcando `ax_fuel_enabled` como frio via
`__builtin_expect` em `ax_tick`. Em `native_c`, `dyn_call` omite verificações
redundantes de nulo/limites de vtable, um ponto fixo `allocation_free_fns` de
mundo fechado estende `allocation_free_iteration` para `dyn_new` de
escalar/struct inline, `dyn_call` sem alocação, chamadas diretas e
locais/atribuições `Type::DynTrait` (omitindo `ax_scope_mark`/`ax_scope_is_empty`
e restringindo a especialização de laço sem medição a
`!self.uses_tasks && !self.module_uses_tasks`), uma verificação estática de
profundidade máxima do DAG de chamadas (`<= 256`) emite `ax_tick()` sem
`ax_enter()`/`ax_leave()` de profundidade TLS em DAGs limitados, e funções AST
pequenas (`f.body.len() <= 8`), não-entrada e
`current_fn_alloc_free && current_fn_depth_bounded` são emitidas como
`static inline`. No Windows, o `link` do Cranelift recua de MSVC `cl` (`NotFound`) para
`link_source` (`clang` ou MinGW-w64 `gcc`, passando `entry.o` para GCC /
`entry.obj` para Clang), e a ligação C nativa prefere `clang` e recua para
MinGW-w64 `gcc` (`-O0 -g3 -fno-omit-frame-pointer` sem `.pdb` em debug e `-O3`
em release; `AX_THREADS` está habilitado no Windows, com `AX_JSON`,
`AX_DB` e `AX_FFI` suportados pelo backend C Windows). Em `axion-runtime`, respostas HTTP usam escrita única em buffer
(`write_all`) e `graceful_close` conforme RFC 7230 §6.6 (`Shutdown::Write` +
drenagem limitada de 100 ms / 4 KiB após descartar `BufReader`) para evitar
resets intermitentes `WSAECONNRESET 10054` no Windows no fechamento e em
respostas 503 busy. O modo nativo
`--debug` suporta programas multifile com `(import "...")`, mapeando linhas e
locais DWARF/PDB (incluindo locais de `try_let`) de volta para cada arquivo
fonte via caminhos canônicos escapados por função e rastreamento `#line` por
linha (`Compiler::debug_line`). Em Linux, isso é verificado com
`readelf --debug-dump=decodedline`, `readelf --debug-dump=info` e `gdb -batch`
entre arquivos importados (`base.ax`, `math.ax` e `main.ax`). JSON nativo usa
uma implementação C independente. O banco nativo usa o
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
concatenação, comprimento Unicode, conversão de u64, console, argumentos,
consulta ao ambiente, listas imutáveis (incluindo listas e mapas aninhados de
profundidade arbitrária tanto no caminho SSA quanto no fallback AST, sobre o
heap linear limitado de 16 MiB via `wasi_records.rs` `alloc_word`/`alloc_words`)
e mapas imutáveis ordenados com chave string `(map T)` (`map_new`, `map_set`,
`map_get`, `map_has`, `map_del`, `map_keys` e `map_len`). As operações de lista
suportadas são `list_new`, `list_len`, `list_get`, `list_push`, `list_set`,
`list_prepend`, `list_remove`, `list_concat`, `list_slice`, `list_reverse` e
`list_sort`. `list_sort` permanece restrito a `str` e escalares numéricos
(`u64`, `i64`, `f32`, `f64`). `list_sort` usa Heapsort iterativo in-place; a
ordenação de ponto flutuante usa comparação em ordem total compatível com
`f32::total_cmp`/`f64::total_cmp` de Rust (preservando `-0.0`, `+0.0`, `-Inf`,
`+Inf` e payloads de NaN), e a ordenação de `(list str)` compara bytes UTF-8
lexicograficamente compatível com `str::cmp` de Rust. A SSA WASI também suporta
`Option*`, `Result*`, `Tuple`, `TupleGet`, `try_let`, `match`, `Select`, `Cast`
(WebAssembly saturante `I64TruncSatF{32,64}{U,S}`), `idiv` (com wraparound em
`i64::MIN / -1`) e `mod` (armadilha para `b <= 0`). Cada valor de lista é
representado como um descritor `i64` empacotado `(len << 32) | ptr`, com
`list_new` vazio representado como `0`. Cada valor de mapa é representado como
um descritor `i64` empacotado `(len << 32) | ptr` (`0` para `map_new` vazio)
apontando para entradas contíguas de 16 bytes `[key: i64, val: i64]` ordenadas
de forma crescente pelos bytes UTF-8 da chave. As atualizações usam semântica
imutável copy-on-write preservando aliases existentes. As checagens de limite
comparam o índice sem sinal completo de 64 bits com o comprimento antes de
reduzir para 32 bits, `list_slice` emite armadilhas em limites inválidos sem
truncamento (non-clamping) e `map_get` emite armadilha para chaves ausentes ou
removidas. O backend usa memória linear limitada a 16 MiB e emite armadilhas
`unreachable` previsíveis em erros de limite, chaves de mapa ausentes,
divisores inválidos em `mod` e OOM do heap. Targets WASM não-WASI rejeitam
tipos de heap e compostos. Divisão inteira, resto e conversões numéricas escalares são suportados. Arquivos de texto suportam `fs_read`,
`fs_write`, `fs_exists` e `fs_delete` com caminhos relativos ao primeiro
diretório preaberto (descritor 3). Structs e enums nominais agora são suportados
em WASI (tanto na SSA via `lower_checked_function_with_context` quanto no
fallback AST, inclusive aninhados em `list`/`map`/`option`/`result`/`tuple`;
`StructNew` sem campos emite `0i64` sem alocação; `copy_with_word` trata
`StructWith`). O fallback AST `Lower` também cobre `option`, `result`, `tuple`,
`tuple_get`, `select`, `cast`, `idiv`, `mod`, `try_let` e `match`, permitindo
combiná-los com `println`, `json_*` e `fs_*`. Todos os 25 builtins JSON puros
(`json_obj`, `json_arr`, `json_null`, `json_from_*`, `json_parse`,
`json_valid`, `json_stringify`, `json_type`, `json_as_*`, `json_get`,
`json_set`, `json_del`, `json_has`, `json_push`, `json_at`, `json_len`,
`json_keys`), além de `eq`/`ne` e `select` em `Type::Json`, estão implementados
em `wasi_json.rs` com descritor marcado de 64 bits reutilizando `wasi_lists` e
`wasi_maps` (parser RFC 8259 estrito, profundidade ≤ 48, rejeição de chaves
duplicadas e lixo residual, `json_len` por escalar Unicode, pares substitutos e
`f64` não finito convertido para `null`). Como ressalva numérica conhecida,
`wasi_json::stringify_f64` formata 15 dígitos decimais significativos (não é
Ryu/Dragonbox shortest-roundtrip completo) e `parse_number` acumula até 18
dígitos decimais significativos em `f64` (ressalva de ~1 ULP em subnormais
extremos ou valores de 17 dígitos). Targets WASM não-WASI continuam rejeitando
`Type::Named`, `Type::Json`, `DynTrait` e `Void`. WASI suporta `dyn Trait` via
`TableSection` (`funcref`), `ElementSection` ativa e `call_indirect` com
trampolins uniformes anexados após os auxiliares WASI (base deslocada para
`start_index + 66` com `wasi_records::clone_record()` em `start_index + 65`),
cobrindo todos os
tipos concretos WASI (escalares, `str`, `list`, `map`, `struct`, `enum`, `json`,
`dyn` aninhado em structs, impls multimétodo fora de ordem, tipos associados,
métodos de trait `void` via `do`/`let _ void`, `(list (dyn T))`, `(map (dyn T))`
e passagem/retorno por auxiliares); auxiliares que passam, armazenam ou
retornam `DynTrait` permanecem na SSA (`ValType::I64`). WASI também suporta
`Type::Ref` (`Ro|Rw` em `wasi_supported_type_inner`) em funções não-entrada com
`LocalEntry { index, abi, ty, is_cell }`, `emit_deep_clone` dirigido por tipo
em 5 fronteiras, `ref_ro`, `ref_rw`, `ref_field`, `ref_tuple_get`, `deref`,
`deref_set`, `end_borrow`, `move` generalizado e `Stmt::Loop { inv: None, .. }`
em `Lower::statements`; WASM não-WASI e funções de entrada WASI continuam
rejeitando `Type::Ref`. WASI também suporta destrutores `Drop` LIFO
determinísticos (`drop_impls` coletado de `module.impls`, SSA por função
controlada por `fn_uses_drop(...)` em vez do `drop_impls.is_empty()` global do
módulo para que auxiliares sem `Drop` em módulos com `Drop` permaneçam na SSA,
com a SSA WASI suportando retorno `Type::Scalar(S::Void)`,
`Instruction::CallEffect` void com `I::Drop` protegido contra underflow de
pilha e `Terminator::ReturnVoid` sse `return_type == Void`, auxiliares transitivos
`(drop_fn_idx, drop_fields_fn_idx)` emitidos após os trampolins cobrindo
`Named` struct/enum incluindo structs `Drop` de 0 campos, `Option`, `Result`,
`Tuple`, `List` em laço reverso de 8B e `Map` em laço reverso AoS de 16B no
offset de valor 8, `drop_scopes` LIFO + `loop_scope_depths` em
parâmetros/instruções/`move`/`match` e rebaixamento preguiçoso `I::If` para
`select` com braços drop/`move`); Proprietários de layout fixo sem `Drop` próprio permitem mover campos e destruir os campos restantes. Movimentos de campos de tipos com `Drop` próprio continuam rejeitados. A atualização de um campo destrutível descarta o valor antigo após avaliar a substituição. Ciclos puros com coleções e referências suportadas em WASI usam limites de profundidade.
A compilação WASI padrão não concede acesso à rede. O alvo explícito `axion wasm-net <file.ax> <function> <output.wasm>` produz um reactor experimental que importa uma operação de `axion_net_v1`. Ele aceita um prefixo puro seguido de uma operação terminal TCP de conexão, envio, recebimento, UDP de associação, envio, recebimento, consulta de endereço local ou fechamento, sem pós-condição. Strings e listas de bytes usam handles do host e o retorno é um handle de resultado do host. O incorporador deve fornecer os imports correspondentes e emitir uma armadilha em erros de protocolo. Os hosts de referência e o exemplo de loopback ficam em `crates/axion-wasm/examples`. Os hosts exigem uma lista explícita de endpoints numéricos permitidos, com limites de 16 sockets, 64 chamadas, 128 handles e 64 KiB por lista de bytes. Operações de socket têm timeout de cinco segundos. O recebimento UDP retorna um resultado com o endereço do remetente e a lista de bytes. A consulta de endereço local retorna o endereço associado sem autorizar seu uso como destino. A associação UDP, os destinos e os remetentes exigem entradas explícitas na lista de permissões. DNS e listeners ficam fora desta ABI. O incorporador também deve limitar a execução do guest. O arquivo de destino deve ser novo.

Em ferramentas de projeto, `axion-pkg` oferece `init`, `tree`, `verify`,
`AXION_PKG_CACHE`, verificação de tipos/traits duplicados e códigos de
diagnóstico distintos (`E6002`/`E6003`/`E6004`). O servidor de linguagem
`axion-lsp` indexa `affine_struct`, `affine_enum` e `ref` (rastreando
argumentos de tipo de usuário em `list_new`, `map_new`, `cast`, `chan_new`,
`none` e `ok`/`err`/`box_new`/`cell_new` com >=3 args em `symbols.rs`),
oferecendo hover para params/`let`/`try_let` locais (exibindo `Type::Ref`,
`Type::Tuple`, `Type::DynTrait`, etc.), efeitos no hover, trait embutida `Drop`
e rodapés `impl <Trait>` em `Struct`/`Enum`, diagnósticos preservando span no
nível superior (`e.function.is_empty()`) e prefixo `{function}: {message}` em
erros de pares/importados, `documentSymbol`, `workspace/symbol`, conclusão entre
arquivos e ciência de workspace `axion.json`/`.axion-deps/`.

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


## Programmatic tool calling experimental

O interpretador aceita `(tool_call "nome.qualificado" args...)` quando o host
fornece um catálogo na checagem e vincula um registro correspondente na execução.
As chamadas exigem `io` e retornam `(result T json)`. Os esquemas aceitam
valores escalares e compostos. Registros são representados por tuplas na ordem
lexicográfica dos campos. O host controla a autorização, negada por padrão.
O verificador modela resultados externos como valores arbitrários. A compilação
híbrida e a ABI WASM suportam subconjuntos restritos. Consulte
[PTC](PTC.pt-BR.md) para conhecer os limites.

Os alvos opcionais `wasm-strings` e `wasm-lists` expõem ABIs independentes sem imports para funções puras de strings e listas escalares. Os limites de memória, operações e requisitos do host estão em `docs/WASM_CORE_STRINGS.pt-BR.md` e `docs/WASM_CORE_LISTS.pt-BR.md`.


O alvo opt-in `axion wasm-net-session` aceita chamadas TCP/UDP encadeadas, listeners TCP com IPs de entrada autorizados, registros DNS fornecidos pelo host, match de resultados, laços e contratos suportados. Ele importa `axion_net_v2`. O ABI e os limites estão em `docs/WASM_NETWORK_SESSIONS.pt-BR.md`. Os alvos core de strings e listas escalares também verificam pré e pós-condições suportadas em execução.
