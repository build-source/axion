# Guia de programação AXION (v0.3)

[English](language.md)

Este guia ensina a escrever programas e aplicações completas para o compilador AXION 0.3. Consulte [specification.md](specification.md) para a gramática EBNF e a semântica detalhada.

## 1. Modelo de programa

Um arquivo `.ax` é um módulo com aliases locais `(type Nome tipo)` opcionais antes das funções e declarações `(import "...")` opcionais no topo seguidas de declarações de função. Cada função declara nome, parâmetros, efeitos, pré-condição opcional, tipo de retorno e corpo, nesta ordem. Os parênteses delimitam cada forma e a operação aparece antes dos argumentos.

```lisp
(fn area_retangulo
  (params (largura f64) (altura f64))
  (eff (pure))
  (ret f64)
  (body
    (let area f64 (mul largura altura))
    (return area)))
```

Comentários começam com `;` e vão até o fim da linha. Identificadores distinguem maiúsculas de minúsculas. Literais inteiros são decimais (`42`, `-7`), floats usam ponto (`3.5`, `0.0`) e strings usam aspas duplas com escapes `\"`, `\\`, `\n`, `\r`, `\t`, `\0`.

## 2. Tipos

| Forma | Uso |
| --- | --- |
| `u64`, `i64` | Inteiros de 64 bits sem e com sinal |
| `f32`, `f64` | Ponto flutuante de 32 e 64 bits |
| `bool` | Booleano (`true` ou `false`) |
| `void` | Ausência de valor (ex.: `store`, `println`, `http_route`) |
| `str` | String UTF-8 imutável |
| `json` | Valor JSON dinâmico |
| `(list T)` | Lista persistente de valores do tipo `T` |
| `(map T)` | Mapa string para valores do tipo `T` |
| `(vec f32 4)` | Vetor SIMD com número fixo de lanes (potência de 2 até 64) |
| `(slice f32 n)` | Sequência contígua com comprimento no parâmetro `n` |
| `(mat f32 rows cols)` | Matriz contígua em ordem de linhas |
| `(ptr (reg r) (ro) (align 4) (slice f32 n))` | Ponteiro com região, permissão e alinhamento |

Elementos de `list` e `map` podem ser escalares, `str`, `json` ou outras coleções, mas não `void`, ponteiros, slices ou matrizes.

## 3. Expressões escalares, strings, JSON e coleções

| Categoria | Operações principais |
| --- | --- |
| Aritmética | `(add a b)`, `(sub a b)`, `(mul a b)`, `(idiv a b)` (inteiros), `(mod a 4)` (divisor literal positivo) |
| Ponto flutuante | `(div a b)`, `(sqrt a)`, `(fma a b c)` (IEEE 754 em `f32`/`f64`) |
| Comparação e lógica | `(eq a b)`, `(ne a b)` (numéricos, `bool`, `str`, `json`), `(lt a b)`, `(le a b)`, `(gt a b)`, `(ge a b)`, `(and p q)`, `(or p q)`, `(not p)` |
| Seleção e conversão | `(select cond a b)` (numéricos, `bool`, `str`, `json`), `(min a b)`, `(max a b)`, `(abs a)`, `(cast f64 x)` |
| Strings (`pure`) | `str_len`, `str_concat`, `str_eq`, `str_contains`, `str_starts_with`, `str_ends_with`, `str_trim`, `str_lower`, `str_upper`, `str_slice`, `str_replace`, `str_split`, `str_from_u64`, `str_from_i64`, `str_from_f64`, `str_from_bool`, `str_to_u64`, `str_to_i64`, `str_to_f64`, `str_is_u64`, `str_is_i64` |
| JSON (`pure`) | `json_obj`, `json_arr`, `json_null`, `json_from_str`, `json_from_u64`, `json_from_i64`, `json_from_f64`, `json_from_bool`, `json_parse`, `json_valid`, `json_stringify`, `json_type`, `json_as_str`, `json_get`, `json_set`, `json_del`, `json_has`, `json_push`, `json_at`, `json_len`, `json_as_u64`, `json_as_i64`, `json_as_f64`, `json_as_bool`, `json_keys` |
| Coleções (`pure`) | `list_new`, `list_push`, `list_get`, `list_set`, `list_len`, `list_remove`, `map_new`, `map_set`, `map_get`, `map_has`, `map_del`, `map_keys`, `map_len` |
| Builders HTTP (`pure`) | `http_json`, `http_text`, `http_status` |

```lisp
(fn limitar_e_dividir
  (params (x i64) (baixo i64) (alto i64))
  (eff (pure))
  (pre (le baixo alto))
  (ret i64)
  (body
    (let parcial i64 (max x baixo))
    (let limitado i64 (min parcial alto))
    (return (idiv limitado 2))))
```

```lisp
(fn saudar_json
  (params (nome str))
  (eff (pure))
  (ret json)
  (body
    (let limpo str (str_trim nome))
    (let saudacao str (str_concat "Ola, " limpo "!"))
    (let obj0 json (json_obj))
    (let obj1 json (json_set obj0 "message" (json_from_str saudacao)))
    (return (json_set obj1 "len" (json_from_u64 (str_len limpo))))))
```

```lisp
(fn contar_itens
  (params (a str) (b str))
  (eff (pure))
  (ret u64)
  (body
    (let xs0 (list str) (list_new str))
    (let xs1 (list str) (list_push xs0 a))
    (let xs2 (list str) (list_push xs1 b))
    (let m0 (map u64) (map_new u64))
    (let m1 (map u64) (map_set m0 "total" (list_len xs2)))
    (return (map_get m1 "total"))))
```

## 4. Variáveis, controle de fluxo e efeitos

- `(let nome tipo expr)` declara uma variável; `(let _ void expr)` descarta um resultado e pode ser repetido no mesmo bloco.
- `(set nome expr)` altera uma variável existente.
- `(do expr)` executa uma expressão por seu efeito colateral.
- `(if cond (then stmt*) (else stmt*)?)` executa um dos ramos conforme `cond` (`bool`). Para o verificador considerar retorno garantido, ambos os ramos devem retornar ou deve haver um `(return ...)` após o `if`.
- `(while cond (inv expr)? stmt*)` repete enquanto `cond` for verdadeira.
- `(loop (idx i tipo inicio fim passo) (inv expr)? stmt*)` itera com limite superior exclusivo e passo positivo.

Chamadas entre funções suportam **subtipagem algébrica de efeitos**: uma função `(eff (io))` pode chamar funções `(eff (pure))` ou `(eff (io))`, mas uma função `(eff (pure))` nunca pode chamar uma função `(eff (io))` (`E2001`). Chamadas recursivas não são suportadas (`E2015`).

```lisp
(fn classificar
  (params (n i64))
  (eff (pure))
  (ret str)
  (body
    (if (lt n 0)
      (then (return "negativo"))
      (else
        (if (eq n 0)
          (then (return "zero"))
          (else (return "positivo")))))))
```

```lisp
(fn soma_while
  (params (n u64))
  (eff (pure))
  (ret u64)
  (body
    (let i u64 0)
    (let total u64 0)
    (while (lt i n)
      (set total (add total i))
      (set i (add i 1)))
    (return total)))
```

```lisp
(fn soma_indices
  (params (n u64))
  (eff (pure))
  (pre (le n 1000))
  (ret u64)
  (body
    (let total u64 0)
    (loop (idx i u64 0 n 1)
      (inv (le i n))
      (set total (add total i)))
    (return total)))
```

## 5. I/O de console, arquivos e banco JSON

Builtins de I/O exigem `(eff (io))`:
- Console e processo: `print`, `println`, `read_line`, `env_get`, `args_len`, `args_get`, `time_now_ms`.
- Arquivos: `fs_read`, `fs_write`, `fs_exists`, `fs_delete`.
- Banco JSON persistente: `db_open`, `db_insert`, `db_get`, `db_list`, `db_update`, `db_delete`, `db_has`, `db_count`.
- HTTP/1.1: `http_new`, `http_route`, `http_listen`, `http_dispatch`.

```lisp
(fn formatar_linha
  (params (chave str) (valor u64))
  (eff (pure))
  (ret str)
  (body
    (return (str_concat chave "=" (str_from_u64 valor)))))

(fn main
  (params)
  (eff (io))
  (ret void)
  (body
    (let msg str (formatar_linha "status" 200))
    (do (println msg))
    (let _ void (println (env_get "AXION_ENV" "dev")))))
```

## 6. Slices, memória, permissões e matrizes

Ponteiros carregam região (`reg`), permissão (`ro`, `rw` ou `frac num den`) e alinhamento em potência de 2. `(load p i)` faz checagem dinâmica; `(load_proved p i)` exige prova estrutural do índice; `(store p i valor)` exige permissão `rw` e retorna `void`. `(borrow_ro p)`, `(borrow_rw p)` e `(move p)` implementam ownership léxico.

```lisp
(fn dobrar_elementos
  (params (n u64)
    (dados (ptr (reg r0) (rw) (align 4) (slice f32 n))))
  (eff (pure))
  (ret u64)
  (body
    (loop (idx i u64 0 n 1)
      (let atual f32 (load_proved dados i))
      (let _ void (store dados i (mul atual 2.0))))
    (return n)))
```

```lisp
(fn ler_primeiro
  (params (n u64)
    (dados (ptr (reg r0) (rw) (align 4) (slice f32 n))))
  (eff (pure))
  (pre (lt 0 n))
  (ret f32)
  (body
    (let leitura (ptr (reg r0) (ro) (align 4) (slice f32 n))
      (borrow_ro dados))
    (return (load leitura 0))))
```

```lisp
(fn pontuar_linhas
  (params
    (rows u64)
    (cols u64)
    (matriz (ptr (reg r0) (ro) (align 4) (mat f32 rows cols)))
    (consulta (ptr (reg r1) (ro) (align 4) (slice f32 cols)))
    (saida (ptr (reg r2) (rw) (align 4) (slice f32 rows))))
  (eff (pure))
  (ret u64)
  (body
    (loop (idx r u64 0 rows 1)
      (inv (le r rows))
      (reduce soma f32 (idx c u64 0 cols)
        (fma (load_proved matriz r c) (load_proved consulta c) soma))
      (let _ void (store saida r soma)))
    (return rows)))
```

## 7. Reduções e vetores SIMD

`(reduce nome tipo (idx i u64 inicio fim) passo)` soma termos com ordem determinística. Para SIMD explícito, declare `(simd lanes)` nos efeitos e garanta divisibilidade na pré-condição.

```lisp
(fn produto_escalar
  (params (n u64)
    (a (ptr (reg r0) (ro) (align 4) (slice f32 n)))
    (b (ptr (reg r1) (ro) (align 4) (slice f32 n))))
  (eff (pure))
  (ret f32)
  (body
    (reduce total f32 (idx i u64 0 n)
      (fma (load_proved a i) (load_proved b i) total))
    (return total)))
```

```lisp
(fn produto_vetorial
  (params
    (n u64)
    (a (ptr (reg r0) (ro) (align 16) (slice f32 n)))
    (b (ptr (reg r1) (ro) (align 16) (slice f32 n))))
  (eff (pure) (simd 4))
  (pre (eq (mod n 4) 0))
  (ret f32)
  (body
    (let acc (vec f32 4) (vsplat f32 4 0.0))
    (loop (idx i u64 0 n 4)
      (inv (and (le i n) (eq (mod i 4) 0)))
      (let va (vec f32 4) (vload_proved a i))
      (let vb (vec f32 4) (vload_proved b i))
      (set acc (vfma va vb acc)))
    (return (vreduce_add acc))))
```

## 8. Contratos, verificação e testes

Regras de domínio puras sobre `u64`, `i64` e `bool`, bem como laços e limites de slices, podem ser verificadas formalmente com `axion_verify` (Z3).

```lisp
(fn evento_valido
  (params (inicio u64) (fim u64))
  (eff (pure))
  (ret bool)
  (body (return (lt inicio fim))))

(fn test_evento_valido
  (params)
  (eff (pure))
  (ret bool)
  (body
    (return (and (evento_valido 10 20)
                 (not (evento_valido 20 10))
                 (not (evento_valido 10 10))))))
```

Comandos da CLI v0.3:
- `axion check main.ax` — analisa e checa tipos/efeitos.
- `axion verify rules.ax` — prova contratos e limites com Z3.
- `axion run main.ax` — executa a aplicação standalone (ou `axion run arquivo.ax fn args...` para uma função específica).
- `axion test tests/axion_app` — executa funções `test_*` (incluindo testes HTTP via `http_dispatch`).
- `axion build arquivo.ax fn saida.o` — gera objeto nativo AOT via Cranelift.

Para construir um CRUD HTTP completo 100% em `.ax`, consulte [http-crud.md](http-crud.pt-BR.md).

## Persistência e BuildDB

As operações `db_*` usam SQLite com WAL quando o caminho termina em `.sqlite` ou `.sqlite3`. Outros caminhos usam o banco JSON existente. A troca de extensão não migra dados.

Para BuildDB remoto, use `builddb_get`, `builddb_insert`, `builddb_put`, `builddb_delete` e `builddb_query` com efeito `(io)`. Todos recebem origem do gateway, token e coleção, seguidos dos argumentos específicos. O retorno JSON inclui `ok`, `status` e `body`. Consulte a seção 13 da especificação para as assinaturas. Guarde tokens no ambiente e valide `ok` antes de usar o corpo. Veja `examples/builddb_crud.ax` no pacote instalado.

Em `loop` e `while`, `(break)` encerra o laço mais interno e `(continue)` avança uma iteração. O interpretador e o backend numérico nativo suportam esses comandos. A verificação SMT depende do fragmento suportado.

## 10. Tipos de domínio e funções

Use tipos nominais para modelar o domínio e trate variantes com `match`
exaustivo. Prefira `(result T E)` para erros recuperáveis e `(option T)` para
ausência. `try_let` propaga o erro de um Result para o retorno da função.

```lisp
(struct Event (id u64) (title str))
(enum Outcome (Accepted Event) (Rejected str))
(fn title (params (event Event)) (eff (pure)) (ret str)
  (body (return (field event title))))
(fn describe (params (outcome Outcome)) (eff (pure)) (ret str)
  (body (return (match outcome
    (case Accepted event (title event))
    (case Rejected reason reason)))))
```

Consulte os exemplos em `examples/domain_types.ax`, `examples/generics_traits.ax`
e `examples/functional.ax` para especialização explícita, traits, funções como
valores, captura parcial, tuplas, macros e constantes. Traits podem usar despacho estático ou objetos dinâmicos com `(dyn Trait)`, `dyn_new` e `dyn_call`.
`(post expressão)` vem depois de `(ret T)` e usa `result` para o retorno.

## 11. Concorrência e serviços

Tarefas, canais, células e atomics exigem `(eff (io))`. Consulte
`examples/tasks.ax` e `examples/synchronization.ax`. Use
`(task_spawn_io função args...)` para funções com efeitos declarados no
chamador. Aguarde com `task_await`. Use `task_cancel` para cancelamento
cooperativo. Uma célula compartilhada permite operações individuais protegidas
por lock. Atomics exigem ordenação de memória literal válida.

`http_request`, `process_run` e `ffi_call` exigem efeitos explícitos. FFI exige
também `(ffi)` e uma biblioteca confiável com o ABI de palavras descrito em
[specification.md](specification.md). Datas UTC usam `time_format_utc` e
`time_parse_utc`, que retornam Result.

## 12. Limites de geração

Gere código de aplicação em `.ax`. Verifique o código com `axion check` e execute
os testes relevantes com `axion test`. Use `axion verify` para o fragmento
suportado pelo SMT. A compilação nativa cobre um subconjunto numérico. Não
prometa suporte nativo a toda a biblioteca ou prova formal de operações de I/O.

Para matemática, consulte a seção 19 da especificação. `math_*` oferece
funções de ponto flutuante, `stats_mean` e `stats_variance` trabalham com
listas de f64, e `fft` usa pares reais e imaginários. Esses recursos são
executados pelo interpretador.

Para CSV, Base64 e gzip, use as conversões tipadas da seção 20 da
especificação. Elas retornam Result. Os bytes são valores u64 entre 0 e 255.

## 13. Recursos adicionais

Use `(dyn Trait)` com `dyn_new` e `dyn_call` para despacho dinâmico de métodos
compatíveis com objetos. Veja `examples/dynamic_traits.ax`. Caixas imutáveis
`(box T)` usam `box_new`, `box_get` e `box_with` e permitem tipos recursivos.

Inteiros grandes usam `bigint` e `big_parse`, `big_add`, `big_sub`,
`big_mul`, `big_div`, `big_cmp` e `big_format`. As operações de aritmética
retornam Result para erros de limite ou divisão.

Consulte as seções 23 e 24 da especificação para rede, sistema de arquivos e
listas. Operações de rede e sistema exigem io e retornam Result. Para distribuir
um programa Linux, `axion package` embute o runtime com o módulo verificado.

## 13. Recursos adicionais

Consulte `examples/dynamic_traits.ax` no repositório
para despacho dinâmico. Caixas imutáveis usam `(box T)`, `box_new`,
`box_get` e `box_with`. Inteiros de precisão arbitrária usam `bigint` e
operações `big_*` com Result.

Operações `sys_*` e `net_*` exigem efeito de I/O. Consulte as seções 22 a 25
da especificação para assinaturas, limites e exemplos. Conversões
`msgpack_*` e `cbor_*` trabalham com JSON e retornam Result.
Para distribuir uma aplicação Linux, `axion package arquivo.ax executavel`
inclui o runtime e o programa verificado. O backend numérico nativo cobre um
subconjunto da linguagem.

## 14. Iteradores

Use `(iter_range inicio fim)` ou `(iter_from_list xs)` para criar um cursor.
Combine com `(iter_map (fnref f) it)` e `(iter_filter (fnref pred) it)`.
`iter_next` retorna Option de um par com valor e próximo cursor.
`iter_collect` retorna Result de uma lista. Veja `examples/iterators.ax`
no repositório e a seção 26 da especificação para limites.

Constantes também aceitam expressões escalares verificadas, por exemplo
`(const Double (mul (constant Base) 2))`. Consulte a seção 16 da especificação.

## 15. PostgreSQL e ferramentas

`pg_connect`, `pg_connect_ca`, `pg_query`, `pg_execute` e `pg_close`
exigem io e retornam Result. Use parâmetros SQL separados e consulte a seção
27 da especificação para TLS e limites. Para álgebra linear f64, veja
`stdlib/src/linalg.ax`.

A CLI oferece `axion lint`, `axion property` e `axion fuzz`. A seção 28
descreve os argumentos e limites dos testes.

## 16. WebAssembly

Use `axion wasm arquivo.ax funcao saida.wasm` para exportar uma função
escalar pura no subconjunto descrito na seção 30 da especificação.

`proto_encode` e `proto_decode` convertem JSON usando
`google.protobuf.Value`. Consulte os limites numéricos na seção 31.

## 17. Futures, empréstimos e executáveis

Consulte as seções 32 a 34 da especificação. Use `(async funcao args...)`
para criar um futuro, `(await futuro)` em funções com efeito io e
`(async_join a b)` para esperar dois futuros concorrentemente. O futuro
é reutilizável e cada espera repete a execução. Use `(do (end_borrow q))`
para encerrar um empréstimo local no escopo da função.

A CLI oferece `axion native arquivo.ax funcao executavel` para Linux e
`axion wasi arquivo.ax funcao saida.wasm` para WASI Preview 1. O backend nativo
aceita strings, console, arquivos, JSON e banco JSON no subconjunto documentado.
WASI aceita strings, console, argumentos e ambiente. Consulte as dependências
e os limites de cada backend na seção 34 da especificação.

## Dados tipados e texto compacto

Use `json_to_cbor` e `cbor_to_json` para intercâmbio binário JSON.
Use `schema_validate` para validar um objeto e `compact_encode` e
`compact_decode` para texto com esquema conhecido. `schema_info` consulta
o esquema e seu fingerprint. `schema_encode` e `schema_decode` usam CBOR
com posições de campos, fingerprint e bytes nativos. `schema_migrate`
recebe os esquemas de origem e destino e o dado. Para lotes, use
`compact_encode_batch` e `compact_decode_batch` com o esquema conhecido.
Todas retornam `(result T json)`. Use `try_let` em funções compatíveis.

O texto contém `Nome@versão#fingerprint:` e os campos na ordem do esquema.
Use os builtins para produzir o prefixo. Dados antigos sem fingerprint
exigem conversão explícita pela CLI com o esquema original confiável.
Consulte a seção 35 da especificação para tipos, escapes e limites.
