# AXION Programming Guide (v0.3)

[Português (Brasil)](language.pt-BR.md)

This guide teaches how to write complete programs and applications for the AXION 0.3 compiler. See [specification.md](specification.md) for the EBNF grammar and detailed semantics.

## 1. Program Model

A `.ax` file is a module with optional local aliases `(type Nome tipo)` before the functions and declarations `(import "...")` optional at the top, followed by function declarations. Each function declares name, parameters, effects, optional pre-condition, return type, and body, in this order. The parentheses delimit each form and the operation appears before the arguments.

```lisp
(fn area_retangulo
  (params (largura f64) (altura f64))
  (eff (pure))
  (ret f64)
  (body
    (let area f64 (mul largura altura))
    (return area)))
```

Comments start with `;` and go until the end of the line. Identifiers distinguish uppercase from lowercase. Integer literals are decimal (`42`, `-7`), floats use a decimal point (`3.5`, `0.0`) and strings use double quotes with escapes `\"`, `\\`, `\n`, `\r`, `\t`, `\0`.

## 2. Types

| Form | Use |
| --- | --- |
| `u64`, `i64` | 64-bit integers with and without sign |
| `f32`, `f64` | 32 and 64-bit floating points |
| `bool` | Boolean (`true` or `false`) |
| `void` | Absence of value (e.g. `store`, `println`, `http_route`) |
| `str` | Immutable UTF-8 string |
| `json` | Dynamic JSON value |
| `(list T)` | Persistent list of values of type `T` |
| `(map T)` | String map to value type `T` |
| `(vec f32 4)` | SIMD vector with fixed number of lanes (power of 2 up to 64) |
| `(slice f32 n)` | Contiguous sequence with length in parameter `n` |
| `(mat f32 rows cols)` | Contiguous matrix in row-major order |
| `(ptr (reg r) (ro) (align 4) (slice f32 n))` | Pointer with region, permission, and alignment |

Elements of `list` and `map` can be scalars, `str`, `json` or other collections, but not `void`, pointers, slices or matrices.

## 3. Scalar expressions, strings, JSON and collections

| Category | Main Operations |
| --- | --- |
| Arithmetic | `(add a b)`, `(sub a b)`, `(mul a b)`, `(idiv a b)` (integers), `(mod a 4)` (positive divisor literal) |
| Floating point | `(div a b)`, `(sqrt a)`, `(fma a b c)` (IEEE 754 in `f32`/`f64`) |
| Comparison and logic | `(eq a b)`, `(ne a b)` (numerics, `bool`, `str`, `json`), `(lt a b)`, `(le a b)`, `(gt a b)`, `(ge a b)`, `(and p q)`, `(or p q)`, `(not p)` |
| Selection and conversion | `(select cond a b)` (numerics, `bool`, `str`, `json`), `(min a b)`, `(max a b)`, `(abs a)`, `(cast f64 x)` |
| Strings (`pure`) | `str_len`, `str_concat`, `str_eq`, `str_contains`, `str_starts_with`, `str_ends_with`, `str_trim`, `str_lower`, `str_upper`, `str_slice`, `str_replace`, `str_split`, `str_from_u64`, `str_from_i64`, `str_from_f64`, `str_from_bool`, `str_to_u64`, `str_to_i64`, `str_to_f64`, `str_is_u64`, `str_is_i64` |
| JSON (`pure`) | `json_obj`, `json_arr`, `json_null`, `json_from_str`, `json_from_u64`, `json_from_i64`, `json_from_f64`, `json_from_bool`, `json_parse`, `json_valid`, `json_stringify`, `json_type`, `json_as_str`, `json_get`, `json_set`, `json_del`, `json_has`, `json_push`, `json_at`, `json_len`, `json_as_u64`, `json_as_i64`, `json_as_f64`, `json_as_bool`, `json_keys` |
| Collections (`pure`) | `list_new`, `list_push`, `list_get`, `list_set`, `list_len`, `list_remove`, `map_new`, `map_set`, `map_get`, `map_has`, `map_del`, `map_keys`, `map_len` |
| HTTP Builders (`pure`) | `http_json`, `http_text`, `http_status` |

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

## 4. Variables, flow control and effects

- `(let name type expr)` declares a variable; `(let _ void expr)` discards a result and can be repeated within the same block.
- `(set name expr)` modifies an existing variable.
- `(do expr)` executes an expression for its side effect.
- `(if cond (then stmt*) (else stmt*)?)` executes one of the branches based on `cond` (`bool`). For the verifier to consider guaranteed return, both branches must return or there must be a `(return ...)` after the `if`.
- `(while cond (inv expr)? stmt*)` repeats while `cond` is true.
- `(loop (idx i tipo inicio fim passo) (inv expr)? stmt*)` iterates with an exclusive upper bound and a positive step.

Function calls support **algebraic subtyping of effects**: a function `(eff (io))` can call functions `(eff (pure))` or `(eff (io))`, but a function `(eff (pure))` can never call a function `(eff (io))` (`E2001`). Recursive calls are not supported (`E2015`).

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

## 5. Console, file, and JSON I/O

IO builtins require `(eff (io))`:
- Console and process: `print`, `println`, `read_line`, `env_get`, `args_len`, `args_get`, `time_now_ms`.
- Files: `fs_read`, `fs_write`, `fs_exists`, `fs_delete`.
- Persistent JSON bank: `db_open`, `db_insert`, `db_get`, `db_list`, `db_update`, `db_delete`, `db_has`, `db_count`.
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

## 6. Slices, memory, permissions and arrays

Pointers carry region (`reg`), permission (`ro`, `rw` or `frac num den`) and alignment in power of 2. `(load p i)` performs dynamic checking; `(load_proved p i)` requires structural proof of the index; `(store p i value)` requires permission `rw` and returns `void`. `(borrow_ro p)`, `(borrow_rw p)` and `(move p)` implement lexical ownership.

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

## 7. Reductions and SIMD vectors

`(reduce name type (idx i u64 start end) step)` sums terms with deterministic order. For explicit SIMD, declare `(simd lanes)` in the effects and ensure divisibility in the pre-condition.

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

## 8. Contracts, verification and tests

Pure domain rules over `u64`, `i64` and `bool`, as well as loops and slice bounds, can be formally verified with `axion_verify` (Z3).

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

CLI commands v0.3:
- `axion check main.ax` — analyzes and checks types/effects.
- `axion verify rules.ax` — proves contracts and bounds with Z3.
- `axion run main.ax` — executes the standalone application (or `axion run file.ax fn args...` for a specific function).
- `axion test tests/axion_app` — executes functions `test_*` (including HTTP tests via `http_dispatch`).
- `axion build file.ax fn output.o` — generates native AOT object via Cranelift.

To build a complete HTTP CRUD 100% in `.ax`, see [http-crud.md](http-crud.md).

## Persistence and BuildDB

The operations `db_*` use SQLite with WAL when the path ends in `.sqlite` or `.sqlite3`. Other paths use the existing JSON database. Extending the file extension does not migrate data.

For remote BuildDB, use `builddb_get`, `builddb_insert`, `builddb_put`, `builddb_delete` and `builddb_query` with effect `(io)`. All receive source from the gateway, token and collection, followed by specific arguments. The returned JSON includes `ok`, `status` and `body`. See section 13 of the specification for the signatures. Save tokens in the environment and validate `ok` before using the body. See `examples/builddb_crud.ax` in the installed package.

In `loop` and `while`, `(break)` ends the innermost loop and `(continue)` advances an iteration. The interpreter and native numeric backend support these commands. The SMT check depends on the supported fragment.

## 10. Domain types and functions

Use nominal types to model the domain and handle variants with `match`
exhaustive. Prefer `(result T E)` for recoverable errors and `(option T)` for
absence. `try_let` propagates an error from a Result to the function return.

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

See the examples in `examples/domain_types.ax`, `examples/generics_traits.ax`
and `examples/functional.ax` for explicit specialization, traits, functions as
values, partial capture, tuples, macros and constants. Traits can use static dispatch or dynamic objects with `(dyn Trait)`, `dyn_new` and `dyn_call`.
`(post expressão)` comes after `(ret T)` and uses `result` for the return.

## 11. Concurrency and services

Tasks, channels, cells and atomics require `(eff (io))`. See
`examples/tasks.ax` and `examples/synchronization.ax`. Use
`(task_spawn_io function args...)` for functions with effects declared in
caller. Wait with `task_await`. Use `task_cancel` for cooperative cancellation
shared cell allows individual operations protected
by lock. Atomics require valid memory ordering literal.

`http_request`, `process_run` and `ffi_call` require explicit effects. FFI also requires
`(ffi)` and a reliable library with the word ABI described in
[specification.md](specification.md). UTC dates use `time_format_utc` and
`time_parse_utc`, which return Result.

## 12. Generation limits

Generate application code in `.ax`. Check the code with `axion check` and execute
the relevant tests with `axion test`. Use `axion verify` for the fragment
supported by SMT. Native compilation covers a numeric subset. No
prometa native support for the entire library or formal proof of I/O operations.

For mathematics, consult section 19 of the specification. `math_*` provides
floating-point functions, `stats_mean` and `stats_variance` work with
lists of f64, and `fft` uses real and imaginary pairs. These features are
executed by the interpreter.

For CSV, Base64 and gzip, use the typed conversions from section 20 of
the specification. They return Result. The bytes are u64 values between 0 and 255.

## 13. Additional Features

Use `(dyn Trait)` with `dyn_new` and `dyn_call` to dispatch dynamic methods
compatible with objects. See `examples/dynamic_traits.ax`. Immutable Boxes
`(box T)` uses `box_new`, `box_get` and `box_with` and allow recursive types.

Large Integers use `bigint` and `big_parse`, `big_add`, `big_sub`,
`big_mul`, `big_div`, `big_cmp` and `big_format`. The arithmetic operations
return Result for limit errors or division.

Consult sections 23 and 24 of the network specification, file system, and
lists. Network and system operations require io and return Result. To distribute
a Linux program, `axion package` embeds the runtime with the verified module.

## 13. Additional resources

Consult `examples/dynamic_traits.ax` in the repository
for dynamic dispatch. Immutable boxes use `(box T)`, `box_new`,
`box_get` and `box_with`. Arbitrary-precision integers use `bigint` and
operations `big_*` with Result.

Operations `sys_*` and `net_*` require I/O effects. Consult sections 22 to 25
of the specification for signatures, limits and examples. Conversions
`msgpack_*` and `cbor_*` work with JSON and return Result.
To distribute a Linux application, `axion package file.ax executable`
includes the runtime and the verified program. The native numeric backend covers a
subset of the language.

## 14. Iterators

Use `(iter_range inicio fim)` or `(iter_from_list xs)` to create a cursor.
Combine with `(iter_map (fnref f) it)` and `(iter_filter (fnref pred) it)`.
`iter_next` returns an Option of a pair with value and next cursor.
`iter_collect` returns a Result of a list. See `examples/iterators.ax`
in the repository and section 26 of the specification for limits.

Constants also accept verified scalar expressions, for example
`(const Double (mul (constant Base) 2))`. See section 16 of the specification.

## 15. PostgreSQL and tools

`pg_connect`, `pg_connect_ca`, `pg_query`, `pg_execute` and `pg_close`
require io and return Result. Use separate SQL parameters and consult section
27 of the specification for TLS and limits. For linear algebra f64, see
`stdlib/src/linalg.ax`.

The CLI offers `axion lint`, `axion property` and `axion fuzz`. Section 28
describes the arguments and limits of the tests.

## 16. WebAssembly

Use `axion wasm file.ax function output.wasm` to export a function
pure scaling in the subset described in section 30 of the specification.

`proto_encode` and `proto_decode` convert JSON using
`google.protobuf.Value`. See the numeric limits in section 31.

## 17. Futures, loans, and executables

See sections 32 to 34 of the specification. Use `(async function args...)`
to create a future, `(await futuro)` in functions with io effects and
`(async_join a b)` to wait for two futures concurrently. The future
is reusable and each wait repeats the execution. Use `(do (end_borrow q))`
to end a local loan within the scope of the function.

The CLI offers `axion native file.ax function executable` for Linux and
`axion wasi file.ax function output.wasm` for WASI Preview 1. The native backend
accepts strings, console, files, JSON and JSON databases in the documented subset.
WASI accepts strings, console, arguments and environment. See the dependencies
and the limits of each backend in section 34 of the specification.

## Typed data and compact text

Use `json_to_cbor` and `cbor_to_json` for binary JSON exchange.
Use `schema_validate` to validate an object and `compact_encode` and
`compact_decode` for text with a known schema. `schema_info` consults
the schema and its fingerprint. `schema_encode` and `schema_decode` use CBOR
with field positions, fingerprint and native bytes. `schema_migrate`
receives the source and destination schemas and the data. For batches, use
`compact_encode_batch` and `compact_decode_batch` with the known schema.
All return `(result T json)`. Use `try_let` in compatible functions.

The text contains `Nome@versão#fingerprint:` and the fields in the order of the schema.
Use the builtins to produce the prefix. Old data without fingerprint
require explicit conversion via the CLI with the original reliable schema.
Consult section 35 of the type specification for types, escapes and limits.
