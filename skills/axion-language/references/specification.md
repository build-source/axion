# Official Specification of the AXION Language (v0.3)

[Português (Brasil)](https://github.com/build-source/axion/blob/main/docs/AXION_SPEC.pt-BR.md)

This document was designed to fit comfortably within the context window of an LLM and to serve as the sole source of truth for code generation, verification, and review in AXION.

## 1. Design Principles (AI-first)
1. **Zero-Ambiguity LL(1) Grammar:** Every composite node starts with a unique mnemonic.
2. **Unique Canonical Form:** No syntactic sugar alternatives or implicit precedence.
3. **ANF (A-Normal Form):** Each intermediate step is named in `(let <name> <type> <expr>)`.
4. **Local Contracts:** Preconditions `(pre ...)`, invariants `(inv ...)`, regions `(reg ...)`, and effects `(eff ...)` remain alongside the function.
5. **Standalone Applications (v0.3):** In addition to high-performance numerical kernels with SMT verification and SIMD, AXION provides native strings, JSON, typed collections, flow control (`if`, `while`, `do`), modules via `import`, persistent JSON database, file/console I/O, and an embedded HTTP/1.1 server — all in files `.ax`.

## 2. EBNF Grammar

The order of the declarations is significant. Generic forms and macros are expanded to the concrete AST before verification.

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

The expression grammar is structural. The arity and types of the operators are validated by the verifier. In particular, `match` contains cases in the form `(case Variante name expression)`.

No more than 64 parentheses can be open at the same time. Exceeding this limit generates `E1013`. A more deeply nested expression should be split with `let`, as in the ANF form.

String literals use double quotes and accept escapes `\"`, `\\`, `\n`, `\r`, `\t`, and `\0`. The wildcard variable `_` can be repeated in `(let _ void <expr>)` without entering the scope.

## 3. Security Rules and Effects
- A function with `(eff (pure))` **cannot** contain operations of `io` or `alloc` (nor call functions that contain them).
- **Algebraic subtyping of effects:** A calling function can invoke any function whose effects are not `pure` contained within its own. Thus, `(eff (io))` can call functions `(eff (pure))` or `(eff (io))`, while `(eff (pure))` **cannot** call functions `(eff (io))` (`E2001`).
- Pointers carry region (`reg`), permission (`ro`, `rw` or `frac num den`) and mandatory alignment in bytes (`align` power of 2).
- `frac num den` requires `den > 0`, `num > 0` and `num <= den`.
- Every variable used in `(set x ...)` or `(return x)` must be previously declared in the scope.
- In loops `(loop (idx i ...) ...)`, the index variable `i` is automatically introduced into the scope of the body and the invariant `(inv ...)`.
- A function with a return type different from `void` must ensure return in all paths; in `(if cond (then ...) (else ...))`, return is guaranteed only when both branches return.
- Parameters and returns accept value types and resource types explicitly typed according to the rules of each operation. See sections 15 to 18 for limits and examples.

## 4. Structured Diagnostic Codes (JSON)
| Prefix / Code | Stage | Meaning |
| :--- | :--- | :--- |
| `E0xxx` | Lexer | Invalid character or malformed literal |
| `E0005` |Lexer | String literal not terminated |
| `E0006` |Lexer | Invalid escape sequence in string literal |
| `E1xxx` |Parser | Grammar LL(1) violation / expected keyword |
| `E1013` | Parser | Maximum parenthesis depth exceeded (64) |
| `E1014` | Parser | String literal expected |
| `E2xxx` | Typeck | Scope, type, region, permission, effect, or signature error |
| `E3xxx` | Verify (SMT) | Formal proof failure / CEGIS counterexample |
| `E5xxx` | Cranelift / Exec | ABI error, alignment, limit, or pre-condition error during execution |
| `E6xxx` | Runtime / CLI | Execution or invalid input error |
| `E6002` | Runtime / CLI | Invalid JSON or incompatible array lengths |

## 5. Canonical Example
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

## 6. SMT Verification

The `axion-verify` checks the initialization and preservation of invariants, the positivity of the step, and the absence of index overflow. The loop's bounds and step are evaluated at entry. The upper bound is exclusive. Integer arithmetic in expressions uses 64-bit representation with wraparound.

The precondition must accept at least one combination of arguments that also satisfies the conditions of the native ABI. If none exists, the `precondition_satisfiable` obligation fails with `E3007` and the body is not evaluated, because the function never executes and all proofs on it would be empty.

Preconditions are hypotheses of the proof. Preservation considers an arbitrary state that satisfies the invariant and the guard. An induction counterexample may represent an unreachable state. After the loop, the invariant and the negation of the guard are used in the subsequent obligations.

The `QF_BV` mode uses 64-bit bitvectors. The `QF_LIA` mode uses bounded integers and modular reduction operations to represent the same arithmetic. Multiplication in `QF_LIA` requires a literal operand. `mod` requires a positive literal divisor and uses signed remainder for `i64`.

The verifier derives from the structure of the loop that the index is greater than or equal to the start. For literal steps, it also derives that the distance to the start is a multiple of the step. In `QF_BV`, this second fact is used only when the step is a power of two. The invariant is optional.

Each `load`, `load_proved`, `vload_proved` and `store` generates the obligation `memory_bounds`, which requires all elements accessed within the length of the slice. In a matrix, the obligation has a limit for each index. Each call generates the obligation `call_precondition` with the arguments substituted in the pre-condition of the called function. The result of a call is arbitrary.

A slice is modeled by address and length. The conditions checked by the native ABI on entry are hypotheses and include alignment, absence of overflow of the range, and separation of slices `rw`. `(disjoint r s)` means that the byte ranges do not overlap or that one of them is empty.

In `reduce`, each term is checked for an arbitrary index of the range and the sum is an arbitrary value.

The content of the slices and matrices, the floating-point values and the vectors are arbitrary in the proof. A floating-point comparison may have any result. Contracts cannot contain these values, memory reads or calls. An approval guarantees the entire contracts, booleans, loops and memory limits, and does not guarantee the numerical correctness of the result.

Types and operations outside of this subset generate an unsupported-resource diagnostic (for example, domain rules pure on `u64`/`i64`/`bool` are checked directly while handlers of `io`/`json`/`str`/`http` are validated by `axion-typeck` and executable tests). An unknown result from the solver or an execution failure prevents the approval.

## 7. Types, regions and lexical loans

The verifier resolves scalar, vector and pure call operations by signature. Reserved names for internal operations are rejected. Call cycles are accepted when all edges of the cycle are tail calls without pending postconditions. Calls accept value arguments (scalars, `str`, `json`, `(list T)`, `(map T)`) and pointer arguments `ro` or `rw` for slices or matrices, with return value. The pointer argument must be an available variable, with compatible permission, sufficient alignment and dimensions matching the length arguments. To pass a `rw` owner to a `ro` parameter, create a `borrow_ro` loan before. Exclusive arguments cannot have active loans or share region with another pointer argument of the call. The ABI checks overlap of exclusive ranges on the function's entry. The call's preconditions must be checked during execution or proven before eliminating the check.

A pointer can be transferred with `(let q <type> (move p))`. After the transfer, `p` becomes unavailable. A loan uses `(borrow_ro p)` or `(borrow_rw p)` during the initialization of a pointer-type variable. The destination type preserves region, alignment, and type of the element. Read-only loans can coexist. An exclusive loan requires permission `rw` and blocks access by the owner. An owner with shared loans cannot be written or transferred. Local loans cannot be moved or borrowed again. Pure functions can return views of parameters under the conditions of section 33. A local loan lasts until explicit termination or the end of the declaration block. Moves in loops and pointer reassignment are conservatively rejected.

Regions with exclusive or fractional permission cannot appear in more than one pointer parameter. Distinct regions represent non-overlapping memory and this condition must be ensured by the caller. A fractional permission must be positive and at most 1. Fractional permissions grant read access.

`(load p i)` and `(store p i value)` require dynamic checking of `i < len` in the memory backend. `store` has type `void` and can be sequenced with `(let _ void (store p i value))` or `(do (store p i value))`. The native backend performs these operations for slices `f32` and `f64` with supported permissions, using boundary checks. `load_proved` requires a loop index whose upper bound is the immutable length of the slice. `vload_proved` also requires zero start, step equal to the number of lanes, and divisibility of the length as a precondition. The structural proof does not depend on invariants declared by the program. The backend must preserve the semantics of exclusive boundaries and increment without overflow.

## 8. Vector reductions

`(vreduce_add v)` sums the lanes from left to right. `(vreduce_add_tree v)` sums the upper half of the lanes to the lower half, lane by lane, and repeats until there is a value. With four lanes, the result is `(v0 + v2) + (v1 + v3)`. The two operations receive a numeric vector and return the element type.

In floating-point, each sum rounds once. The order is part of the semantics and no backend can alter it, therefore the two operations may differ in the last bits. The sign and payload of a NaN are not specified. In integers, the sum uses wraparound and the two orders produce the same value.

The tree allows for simultaneous sums and is faster. The error rounding limit of the reduction grows with the logarithm of the number of lanes, instead of growing with the number itself. The number of lanes also defines the order of the sums in the loop and is part of the program.

## 9. Reductions

`reduce` sums one term for each index in a range and declares the result.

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

The general form is `(reduce acc type (idx i u64 início fim) passo)`. The end is exclusive and an interval with a start greater than or equal to the end is empty. The index is read-only and exists only in the step. After the command, `acc` is a common variable.

The step accepts two forms. Any other form generates the diagnostic `E2016`.

- `(add acc x)` adds the term `x`. The type is `u64`, `i64`, `f32` or `f64`.
- `(fma x y acc)` adds the product of `x * y` with a single rounding. The type is `f32` or `f64`.

Terms can read slices, call pure functions and use other variables. They cannot use `acc`, therefore they are independent of each other. `load` checks the limit and `load_proved` requires that the end is the length of the slice. If a term fails, the entire function fails.

### Scalar arithmetic and floating-point operations

- `(idiv a b)` calculates the integer division for `u64` or `i64`.
- `(mod a lit)` calculates the integer remainder with a positive literal divisor (`u64` or `i64`).
- `(fma a b c)` calculates `a * b + c` with a single rounding.
- `(div a b)` calculates the floating-point quotient.
- `(sqrt a)` calculates the square root.

`fma`, `div` and `sqrt` follow the IEEE 754 standard and accept only `f32` or `f64`, with the same type in all operands. Floating-point division by zero results in infinity or NaN and the square root of a negative number results in NaN.

### Comparison, selection and conversions

- `(eq a b)` and `(ne a b)` accept values of the same type: numeric, `bool`, `str` or `json`.
- `(select condição a b)` evaluates the three operands and returns `a` when the condition is true, or `b` if false. The alternatives have the same comparable type by equality: numeric, `bool`, `str` or `json`.
- `(min a b)` and `(max a b)` receive scalar numeric values of the same type. They use strict comparison and choose the second operand when the comparison is false, including in ties and comparisons with NaN.
- `(abs a)` preserves the type. For `u64` it is the identity. For `i64`, the minimum representable remains the same by wraparound. For floats, the sign is removed.
- `(cast type value)` converts between `u64`, `i64`, `f32` and `f64`. Between 64-bit integers, it preserves the bits. Conversions from float to integer truncate toward zero and saturate at the destination limits, with NaN converted to zero. Conversions to float follow the precision of the destination.

The SMT verifier models conversions between integers exactly. Values from float conversions are arbitrary in the proof. Conversions involving floats are rejected in verified contracts.

### Default order

In floating-point, sums in different orders can have different results. The order is part of the language. It depends only on the number of elements in the range and the size `t` of the type in bytes.

1. The range is divided into blocks of `32768 / t` elements, which are 8192 in `f32` and 4096 in `f64`. The last block may be smaller.
2. A block has `256 / t` partial sums, which are 64 in `f32` and 32 in `f64`. If it has fewer than `512 / t` elements, use half of them. All start at -0.0. The element `k` of the block is added to the partial sum `k mod quantidade`.
3. The upper half of the partial sums is added to the lower half, and this process repeats until there is one left.
4. The blocks are summed in a tree. The left side has the largest power of two less than the number of blocks, and the rule applies again to each side.

The sum of an empty interval is +0.0. The value -0.0 does not affect any sum, therefore a partial sum with no elements has no effect.

The result has the same bits in any backend and with any number of threads, because the work division does not change the order. The sign and payload of a NaN are not specified. In integers, the sum uses wraparound and all orders produce the same value.

### Multiple reductions

A program can have multiple reductions of the same interval, such as the three sums of cosine similarity in `examples/cosine_f32.ax`. The compiler can calculate all of them in a single memory read. Each sum maintains its default order, therefore the bits are the same with or without this optimization.

## 10. Matrices

`(mat f32 linhas colunas)` describes a matrix of `linhas * colunas` elements. The elements of a row are consecutive in memory and the next row starts right after, without any space between them. The two dimensions are parameters `u64`. They cannot change during the function, as the length of a slice.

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

- An access has an index for each dimension, the row and then the column: `(load m r c)`, `(store m r c value)`, `(load_proved m r c)` and `(vload_proved m r c)`. Another quantity of indices generates `E2008`.
- Each index is compared with its own dimension. An out-of-bounds column is an error even when the position exists in the next row.
- `load_proved` and `vload_proved` require the proof of the two indices. The elements of `vload_proved` are consecutive in the row, therefore the proof of the number of lanes is valid for the column.
- Permissions, regions and borrows are the same as slices.

In the ABI the matrix is the address of the first element. The function input rejects dimensions whose product exceeds 64 bits or the address space. In the typed Rust API the matrix is a slice with all the rows. Its dimensions continue in the signature, except those that some slice already brings.

A loop that keeps a value for each row is the recommended way to compare a vector with many others. The compiler can calculate several rows at the same time and divide them among the cores, without changing any bit.

## 11. Standalone Applications (v0.3)

Since version 0.3, AXION supports complete standalone applications 100% in files `.ax`, including CLIs, REST/CRUD HTTP services with JSON persistence and composite modules composed by `import`.

### 11.1 Modules and `import`
At the top of a file `.ax`, declarations `(import "caminho/relativo.ax")` include the functions of other modules `.ax` before the check and execution by the CLI (`axion run`, `axion check`, `axion verify`, `axion test`).

### 11.2 Flow Control and Sequencing
- `(if cond (then stmt*) (else stmt*)?)`: evaluates `cond` (`bool`) and executes only the chosen branch. The branch `else` is optional. Each branch has its own lexical scope.
- `(while cond (inv expr)? stmt*)`: repeats while `cond` (`bool`) is true.
- `(do expr)`: evaluates an expression (typically for the side effect of `void`, such as `println`, `fs_write`, `http_route`).
- `(let _ void expr)`: equivalent form for discarding a result or sequencing effects; can be repeated in the same block.

### 11.3 Application Types
- `str`: immutable UTF-8 string.
- `json`: dynamic JSON value (`null`, `bool`, number, `str`, array or object).
- `(list T)`: immutable/persistent list of elements of type value `T`.
- `(map T)`: string→`T` map of values of type `T`.

Elements of `list` and `map` cannot be `void`, pointers, slices or arrays.

### 11.4 Pure Builtins (do not require `(io)`)
| Category | Signatures |
| :--- | :--- |
| Mathematics and comparison | `add`, `sub`, `mul`, `idiv(a,b)->u64\|i64`, `mod(a,lit)->u64\|i64`, `eq`, `ne`, `lt`, `le`, `gt`, `ge`, `and`, `or`, `not`, `select(c,a,b)`, `min`, `max`, `abs`, `cast(ty,x)`, `fma`, `div`, `sqrt` |
| Strings | `str_len(s)->u64`, `str_concat(a,b,...)->str`, `str_eq(a,b)->bool`, `str_contains(a,b)->bool`, `str_starts_with(a,b)->bool`, `str_ends_with(a,b)->bool`, `str_trim(s)->str`, `str_lower(s)->str`, `str_upper(s)->str`, `str_slice(s,start,end)->str`, `str_replace(s,from,to)->str`, `str_split(s,sep)->(list str)`, `str_from_u64(x)->str`, `str_from_i64(x)->str`, `str_from_f64(x)->str`, `str_from_bool(x)->str`, `str_to_u64(s)->u64`, `str_to_i64(s)->i64`, `str_to_f64(s)->f64`, `str_is_u64(s)->bool`, `str_is_i64(s)->bool` |
| JSON | `json_obj()->json`, `json_arr()->json`, `json_null()->json`, `json_from_str(s)->json`, `json_from_u64(x)->json`, `json_from_i64(x)->json`, `json_from_f64(x)->json`, `json_from_bool(x)->json`, `json_parse(s)->json`, `json_valid(s)->bool`, `json_stringify(j)->str`, `json_type(j)->str`, `json_as_str(j)->str`, `json_get(j,k)->json`, `json_del(j,k)->json`, `json_set(j,k,v)->json`, `json_has(j,k)->bool`, `json_push(j,v)->json`, `json_at(j,i)->json`, `json_len(j)->u64`, `json_as_u64(j)->u64`, `json_as_i64(j)->i64`, `json_as_f64(j)->f64`, `json_as_bool(j)->bool`, `json_keys(j)->(list str)` |
| Builders HTTP | `http_json(status:u64, body:json)->json`, `http_text(status:u64, body:str)->json`, `http_status(status:u64)->json` |
| Collections | `list_new(T)->(list T)`, `list_push(xs,v)->(list T)`, `list_get(xs,i)->T`, `list_set(xs,i,v)->(list T)`, `list_len(xs)->u64`, `list_remove(xs,i)->(list T)`, `map_new(T)->(map T)`, `map_set(m,k,v)->(map T)`, `map_get(m,k)->T`, `map_has(m,k)->bool`, `map_del(m,k)->(map T)`, `map_keys(m)->(list str)`, `map_len(m)->u64` |

### 11.5 I/O Builtins (require `(eff (io))`)
| Category | Signatures |
| :--- | :--- |
| Console and process | `print(s)->void`, `println(s)->void`, `read_line()->str`, `env_get(k,def)->str`, `args_len()->u64`, `args_get(i)->str`, `time_now_ms()->u64` |
| File system | `fs_read(p)->str`, `fs_write(p,c)->void`, `fs_exists(p)->bool`, `fs_delete(p)->bool` |
| Persistent JSON database | `db_open(p)->str`, `db_insert(db,tbl,rec)->json`, `db_get(db,tbl,id)->json`, `db_list(db,tbl)->json`, `db_update(db,tbl,id,rec)->json`, `db_delete(db,tbl,id)->bool`, `db_has(db,tbl,id)->bool`, `db_count(db,tbl)->u64` |
| HTTP/1.1 Server | `http_new()->str`, `http_route(r,method,pattern,handler)->void`, `http_listen(r,addr)->void`, `http_dispatch(r,method,path,body[,headers])->json` |

### 11.6 `http_route` Contract
In `(http_route router method pattern handler)`:
- All four arguments have type `str`.
- When `handler` is a string literal, the static verifier (`axion-typeck`) requires that the function exists in the same module, has signature `(params (req json))` → `(ret json)`, and that all its non-`pure` effects are declared in the calling function.
- `http_listen` serves the router in HTTP/1.1 on the indicated address (e.g., `"127.0.0.1:8080"`).
- `http_dispatch` executes a memory request directly against the router, ideal for 100% integration tests in `.ax`.

## 12. SQLite Type and Storage Aliases

A `(type Nome type)` statement defines a transparent alias in the file, before the functions and after the imports. The type must be builtin or a previous alias. Aliases are local to the file, do not create nominal types, and are expanded before checking and hashing. A scalar alias can also be used as an element of a slice or array. Duplicate names and internal type names are rejected with E1015.

```lisp
(type Contagem u64)
(fn incremento (params (n Contagem)) (eff (pure)) (ret Contagem)
  (body (return (add n 1))))
```

The `db_*` functions select SQLite for paths ending in `.sqlite` or `.sqlite3`. The other paths preserve the existing JSON storage. SQLite uses WAL, indexed by collection and ID, transactions for insertion, and a sequence per collection. The body of each document remains JSON. An existing JSON file is not automatically converted. Backup and explicitly migrate your data before changing the path. The current API provides document-level operations, without arbitrary SQL queries.

## 13. BuildDB Gateway

`builddb_*` operations are I/O and require `(eff (io))`. The client uses the Data API HTTP of BuildDB Gateway with Bearer authentication. The first argument is the HTTPS source of the gateway. HTTP is accepted only in loopback IP addresses for development. The second argument is the token without the Bearer prefix and the third is the collection.

| Operation | Additional Arguments | Destination |
| --- | --- | --- |
| `builddb_get` | id | GET /v1/collections/{collection}/docs/{id} |
| `builddb_insert` | JSON object | POST /v1/collections/{collection}/docs |
| `builddb_put` | id, JSON object | PUT /v1/collections/{collection}/docs/{id} |
| `builddb_delete` | id | DELETE /v1/collections/{collection}/docs/{id} |
| `builddb_query` | JSON object of query | POST /v1/collections/{collection}/query |

All return `json` with `status`, `ok` and `body`. Check `ok` before using the body. Status 202 may indicate pending approval and returns `ok=false`. HTTP errors preserve the status and the body. Transport failures, TLS, invalid response or response above 4 MiB generate diagnostic E5040. Redirects are not followed. Do not register tokens in code or logs.

The example [builddb_crud.ax](https://github.com/build-source/axion/blob/main/examples/builddb_crud.ax) reads BUILDDB_GATEWAY and BUILDDB_TOKEN from the environment. Use credentials with minimal permissions. The query uses the structured format of the Gateway and is subject to access policies and RLS. This integration does not implement the binary Wire protocol, HTTP request transactions, or client-side field encryption.

## 14. Loop Control

`(break)` ends the innermost loop. `(continue)` advances to the next iteration. Both are valid within `loop` and `while`; outside of them they generate E2017. The runtime and native numeric backend execute these commands on the supported subset. The SMT checker still rejects them.

## 15. Domain Types and Specialization

`(struct Event (id u64) (title str))` declares a nominal type. Build with
`(new Event 1 "Encontro")`, read with `(field event title)` and produce a copy
with `(with event title "Novo")`. `(enum Status (Ready) (Failed str))` declares
variants, built by `(variant Status Failed "error")` or
`(variant Status Ready)`. Use `(match status (case Ready _ ...) (case Failed reason ...))`.
All cases must be present. The wildcard discards the content of the variant.

`(option T)` uses `(some value)` and `(none)`. `(result T E)` uses
`(ok value)` and `(err error)`. The expected type is necessary when one of
the types cannot be inferred. `(try_let value T expression)` extracts an Ok or
returns immediately the Err from the function. The function must return a Result
with the same error type. Execution errors continue to be diagnostic
runtime structured.

followed by `(generic_struct Pair (types A B) (first A) (second B))`
`(instantiate Pair (types u64 str) CountPair)` creates a concrete type.
`generic_enum` works the same way for variants. Functions use
`(generic (types T) (fn identity ...))` and
`(specialize identity (types u64) identity_u64)`. The specialization is explicit.
There is no automatic inference, constant parameters, or recursively generic types.
Generic declarations are local to the file.

Traits describe pure methods. `(trait Described (describe (types Self) str))`
and `(impl Described Event (describe describe_event))` allow
`(dispatch Described Event describe event)`. The implementation points to a
function with a compatible signature. The dispatch is resolved during source analysis.
Trait objects are also available in section 21.

`(tuple u64 str)` is built with `(tuple 1 "a")` and accessed by
`(tuple_get pair 0)`, with literal index. Short integers are types of
interpreter value, with modular arithmetic on the declared width.
Use `(cast i32 x)` for explicit conversion. Native and SMT support for these
types is still limited.

See [domain_types.ax](https://github.com/build-source/axion/blob/main/examples/domain_types.ax) and
[generics_traits.ax](https://github.com/build-source/axion/blob/main/examples/generics_traits.ax).

## 16. Functions, contracts and expansion

`(fnref f)` creates a pure function value. `(capture f a b)` fixes the first
arguments of a pure function and `(apply f x)` applies the rest.
The type is `(fn_type (types u64) u64)`. For lists, use
`(list_map f xs)`, `(list_filter predicate xs)` and
`(list_fold f initial xs)`. `(parallel_map f xs)` preserves the order and uses
a pool of threads. Functions with side effects cannot be captured by `fnref`
or `capture`.

The post-condition comes after `(ret T)`. The name `result` represents the return and
parameters represent their input values. The interpreter checks the
post-condition on each return. The SMT verifier supports the scalar
verifiable fragment. The C backend checks postconditions at runtime. The coverage of Cranelift depends on the compiled subset. Direct or mutual recursive calls in return position use a trampoline.
Cycles with non-final calls or pending postconditions are rejected.

`(const Factor 3)` and `(constant Factor)` replace a literal. A macro
`(macro square (params x) (mul x x))` is used by `(expand square 4)`.
The expansion accepts a restricted set of pure operators and is limited in
depth. Scalar constants calculated accept verified integer operations
(add, sub, mul, idiv, mod), comparisons, boolean operations, select and
str_concat. References to previous constants use `(constant Nome)`.
Constant arithmetic uses 64-bit signed integers with checking
overflow. Overflow and invalid divisors are rejected during compilation. Derivation
automatic and reflection are not yet available.

See [functional.ax](https://github.com/build-source/axion/blob/main/examples/functional.ax).

## 17. Tasks and synchronization

Operations in this section require `(eff (io))`. Declare `(channel T)` and create
with `(channel_new)` in a typed context. `(channel_send ch value)` returns
false when the channel is closed or full. `(channel_recv ch)` blocks
until receiving a value or until the channel is closed and becomes empty, and returns Option.
`(channel_close ch)` closes the channel and wakes up the readers. The queue has a limit of
65.536 messages.

`(task_spawn (fnref f) args...)` starts a pure function. For functions with
effects, use `(task_spawn_io name args...)` and declare their effects in the caller.
`(task_await job)` waits for the result and can only be used once per
task. `(task_cancel job)` requests cooperative cancellation. When releasing the
last handle, the runtime requests cancellation and waits for the thread. External
blocking operations can delay completion. Tasks are not available
with shared fuel limit. Futures with `await` use the Tokio executor
as per section 32. `parallel_map` uses a reusable pool for pure work.

`(cell_new value)` creates a shared cell of type `(cell T)`.
`cell_get`, `cell_set` and `cell_swap` synchronize access via internal RwLock.
Each operation is indivisible, but a sequence of calls is not a transaction.

`(atomic_new 0)` creates `atomic_u64`. Use `(atomic_load x "acquire")`,
`(atomic_store x 4 "release")` and `(atomic_add x 1 "seq_cst")`. The sum returns
the previous value and operates modulo. The ordering is a verified literal
statically. Load accepts relaxed, acquire and seq_cst. Store accepts relaxed,
release and seq_cst. Add also accepts acq_rel.

See [tasks.ax](https://github.com/build-source/axion/blob/main/examples/tasks.ax) and
[synchronization.ax](https://github.com/build-source/axion/blob/main/examples/synchronization.ax).

## 18. Services and interoperability

`(time_format_utc millis)` returns `(result str str)` in RFC 3339 UTC.
`(time_parse_utc text)` returns `(result u64 str)` in milliseconds since
1970. They are pure operations. Dates prior to the epoch are rejected.

`(process_run programa args)` requires io, receives `(list str)` and returns JSON
with success, code, stdout, stderr and truncated. It does not use shell. Each stream
is limited to 4 MiB in capture. The process may block until completion.

`(http_request método url corpo)` requires io and returns JSON with status and body.
Accepts HTTP and HTTPS, without redirection, with a 15-second timeout and a limit
of 4 MiB. The body is UTF-8 text. Transport errors generate
structured diagnostics.

`(ffi_call biblioteca símbolo palavras)` requires `(eff (io) (ffi))` and receives
`(list u64)`. Returns JSON with status and word. Use only native
reliable libraries with a symbol that implements exactly
`int32_t symbol(const uint64_t *args, uint64_t *result)`. The list must have
the expected quantity by the function. The library cannot retain the pointers.
Loading incompatible native code may terminate the process or corrupt
memory. The API does not infer C signatures, size, or structure layout.

## 19. Additional Mathematics

`math_sin`, `math_cos`, `math_tan`, `math_exp`, `math_ln` and
`math_log2` receives f32 or f64. `math_pow` and `math_atan2` receive two
operands of the same type. Angles are expressed in radians. The results
follow the floating-point functions of the platform and may include NaN.

`(random_u64 seed)` calculates a deterministic output SplitMix64 for the given
state. It is not a cryptographic generator. `stats_mean` and `stats_variance`
receive `(list f64)` and return `(option f64)`. The variance is population.
Empty lists or non-finite values produce None.

`complex_add` and `complex_mul` operate on `(tuple f64 f64)`, with the real part
first. `(fft valores inversa)` receives a list of these pairs and a
boolean. Returns `(result (list (tuple f64 f64)) str)`. The transform
radix-2 accepts lengths from 1 to 65.536, in powers of two. The inverse
normalizes by length. See [math.ax](https://github.com/build-source/axion/blob/main/examples/math.ax).

## 20. Formats and compression

The conversions return `(result T str)` to allow processing of invalid inputs
All are pure.

| Operation | Input | T |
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

Each byte must be between 0 and 255. The binary list and the decompressed result
have a limit of 1 MiB. CSV accepts fields with quotes, duplicated quotes and line breaks
in fields. There is no special treatment of headers. The output uses
fields with quotes and CRLF. The limit is 4 MiB of text and 100,000 fields.

MessagePack and CBOR use the JSON data model. Native binary values,
tags and keys that are not strings do not belong to the interface. The conversion
limits binary and text data to 1 MiB, with up to 100,000 elements and
64 levels of nesting.

## 21. Trait objects and allocated values

`(dyn Labelled)` represents a trait object. Each method must receive
`Self` as the first parameter and cannot use `Self` in the other parameters
or in the return. The implementations must point to pure functions.
`(dyn_new Labelled Event event)` packages a concrete value and
`(dyn_call object label)` selects the implementation in execution. Arguments
additional come after the method name. See
[dynamic_traits.ax](https://github.com/build-source/axion/blob/main/examples/dynamic_traits.ax).

`(box T)` stores a value in the heap with reference count.
`(box_new value)` creates the box, `(box_get box)` retrieves the value and
`(box_with box value)` creates a new box. Boxes are immutable and can
be shared. A nominal type may contain a box of its own type,
allowing finite recursive structures.

## 22. Arbitrary Precision Integers

`bigint` uses arbitrary precision integers with an operational limit of
65.536 bits. `big_parse` receives a decimal string and returns
`(result bigint str)`. `big_add`, `big_sub`, `big_mul` and `big_div`
return the same result type. Division truncates toward zero and
rejects zero divisor. `big_cmp` returns i64 with -1, 0 or 1.
`big_format` returns the decimal representation.

## 23. Network and operating system

The operations below require `(eff (io))` and return `(result T str)`.
Network handles are valid only in the runtime that created them.
Close them with `net_close` when done. The runtime releases the rest when it exits.

| Operation | Arguments | T |
| --- | --- | --- |
| `net_dns` | host:port address | (list str) |
| `net_tcp_connect`, `net_tcp_listen`, `net_udp_bind` | address | str |
| `net_tcp_accept`, `net_local_addr` | handle | str |
| `net_tcp_send` | handle, bytes | u64 |
| `net_tcp_recv` | handle, maximum | (list u64) |
| `net_udp_send` | handle, destination, bytes | u64 |
| `net_udp_recv` | handle, maximum | (tuple str (list u64)) |
| `net_close` | handle | bool |

TCP can return partial reads and an empty list at the end of the connection. UDP returns
the source address and rejects datagrams larger than the requested limit.
Socket operations use a timeout of five seconds. DNS resolution depends
on the system resolver. Up to 1,024 handles and 1 MiB per read are allowed.
Each byte must be between 0 and 255.

| Operation | Arguments | T |
| --- | --- | --- |
| `sys_mkdir`, `sys_remove_dir`, `sys_remove_file` | path | bool |
| `sys_read_dir` | path | (list str) |
| `sys_join`, `sys_rename` | path, path | str or bool respectively |
| `sys_parent`, `sys_canonicalize` | path | str |
| `sys_metadata` | path | json |
| `sys_permissions` | path, mode POSIX decimal | bool |
| `sys_read_bytes` | path | (list u64) |
| `sys_write_bytes` | path, bytes | bool |
| `sys_monotonic_ms` | none | u64 |

Directory names are sorted. Directory removal requires that it be
empty. Binary read and write have a limit of 1 MiB. POSIX permissions
return an error on platforms without support. The monotonic clock measures the time
since the creation of the runtime.

## 24. Additional collections

`list_reverse`, `list_sort`, `list_concat`, `list_prepend` and
`list_slice` create new lists. `(list_slice xs inicio fim)` uses a semi-open range
and signals invalid indices. `list_sort` accepts numbers and strings,
with total ordering of floats. Maps use sorted string keys.
The `stdlib/src/collections.ax` library provides examples of stack, queue,
deque, priority queue and string set.

## 25. Signed executables and packages

In Linux, `axion package program.ax executable` creates an independent executable
with the AST verified and the runtime embedded. The file requires the system libraries of
the AXION binary. The program receives arguments by
`args_get`. The BLAKE3 checksum detects corruption and does not authenticate the executable.
This format runs the application in the built-in interpreter. The command
`axion build` continues generating native objects for the supported subset.

```sh
axion-pkg keygen private.pk8 public.key
axion-pkg publish-signed ./projeto ./registro private.pk8
axion-pkg fetch-signed https://registro.exemplo demo 1.0.0 HASH_BLAKE3 ./destino public.key
```

The Ed25519 signature is highlighted in `.axpkg.sig` and authenticates an identifier
domain and the BLAKE3 hash of the file. Distribute the public key through a reliable channel
protect the private key. The publication still requires a package without
dependencies.

### 23.1 WebSocket

`net_ws_connect` receives a URL `ws://` or `wss://` and returns a handle.
The WSS client validates certificates using public roots. To accept a
connection, create a listener with `net_tcp_listen` and pass your handle to
`net_ws_accept`. The server accepts WebSocket over TCP without TLS.
`net_ws_send` receives handle and text and returns bool. `net_ws_recv` returns
text. All return Result and require io. Binary messages are not accepted.
The message limit is 1 MiB. Use `net_close` to release the handle.

## 26. Lazy iterators

The type `(iter T)` represents a persistent cursor. The operations are pure
when their callbacks are pure functions.

| Operation | Input | Output |
| --- | --- | --- |
| `iter_range` | start u64, end u64 | (iter u64) |
| `iter_from_list` | (list T) | (iter T) |
| `iter_map` | function T → U, (iter T) | (iter U) |
| `iter_filter` | function T → bool, (iter T) | (iter T) |
| `iter_next` | (iter T) | (option (tuple T (iter T))) |
| `iter_collect` | (iter T) | (result (list T) str) |

The end of the range is exclusive. Map and filter execute their callbacks when
the cursor is consumed. `iter_next` returns the value and the next cursor. The original
cursor remains valid. The composition accepts up to 64 steps. Each consumption
examines up to 1,000,000 source elements. The collection limits the output to
100,000 elements and returns Err when the limit is exceeded. See
[iterators.ax](https://github.com/build-source/axion/blob/main/examples/iterators.ax).

## 27. PostgreSQL

The operations require `(eff (io))` and return `(result T str)`.

| Operation | Arguments | T |
| --- | --- | --- |
| `pg_connect` | PostgreSQL URL | str |
| `pg_connect_ca` | URL, certificates CA in PEM | str |
| `pg_query` | handle, SQL SELECT, (list str) | json |
| `pg_execute` | handle, SQL, (list str) | u64 |
| `pg_close` | handle | bool |

The connection requires TLS with certificate validation and server name validation.
`pg_connect` uses public roots. `pg_connect_ca` uses only the authorities
provided. The URL must contain a TCP host and database, without query parameters.
Read credentials from the environment. The handles are local to the runtime and must be
closed when finished.

The parameters are sent separately from SQL as text. Use `$1::text`
and explicit conversions when necessary, for example `$1::text::bigint`.
`pg_query` receives a query that can be used as a subquery and returns
a JSON array of rows. `pg_execute` returns the count of affected rows.
There are limits of 64 parameters, 64 KiB per parameter and SQL, 1,000 rows per
query, 16 KiB per row and 4 MiB of result. The connection uses initial timeouts
of five seconds for connection, instructions and locks.

The real integration test requires `AXION_TEST_POSTGRES_URL` and
`AXION_TEST_POSTGRES_CA`, with the second variable being the path to the PEM file.

The integration test runs in the compiler suite with these variables configured.

## 28. Analysis and testing of properties

```sh
axion lint programa.ax
axion lint programa.ax --deny-warnings
axion property examples/properties.ax add_commutes 42 1000
axion fuzz 42 10000
```

The linter reports unused variables and unreachable code with codes and spans
of function when available. Names starting with `_` are ignored.
`--deny-warnings` makes the warnings failures of the command.

A property is a pure function that returns bool and receives up to eight values
u64, i64 or bool. The generator uses the seed provided, includes edge values
and reduces found counterexamples. Cases that violate the pre-condition are
counted as ignored. The execution has a fuel limit per case.
Mutation fuzzing covers lexer, parser, typechecker and hash, with seed
reproducible. It still does not use code coverage to guide mutations.

## 29. Linear algebra of the standard library

`stdlib/src/linalg.ax` offers scalar product, sum and scaling of vectors,
transposition and multiplication of f64 matrices in row order. The functions
return Result and validate dimensions. The examples use persistent lists and
they are suitable for small matrices. For large kernels, consult the backend
numeric and the typed matrices of section 10.

## 30. WebAssembly

`axion wasm program.ax function output.wasm` generates a WebAssembly module
validated for the selected function. The export has the same name as the function.
The backend accepts scalar pure functions without contracts, direct calls
acyclic, basic arithmetic, comparisons, if, while, break and continue.
Instructions outside of this subset generate E5060.

u64 and i64 use the WebAssembly i64 type. In JavaScript, use BigInt and
`BigInt.asUintN(64, value)` to interpret u64 results. Bool uses i32
with values 0 and 1. f32 and f64 use the corresponding types. The backend
does not yet provide linear memory for composite values or components WASI.

## 31. Protobuf Value

`proto_encode` converts JSON into bytes compatible with
`google.protobuf.Value`. `proto_decode` performs the inverse conversion.
Both return `(result T str)` and are pure. The format uses the Struct and ListValue representation.
Standard. The binary limit is 1 MiB.

Protobuf Value represents numbers as double. The encoding rejects integers
outside the exact range of ±2^53. The decoding rejects infinite numbers.
Objects are encoded with ordered keys. The interface covers the standard type
Value and still does not compile user-defined schemas `.proto`.

## 32. Futures and asynchronous waiting

`(async name argumentos...)` creates a lazy future for a function
declared. The effects of the function must be declared in the caller.
`async`, `async_delay`, `async_join` and `await` require io.
`(await futuro)` executes the future. `(async_join a b)` creates a
future whose result is a tuple with the results of a and b. The waiting
conducts both concurrently. `(async_delay milliseconds value)` creates
an asynchronous timer with a one-day limit.

```lisp
(fn dobro (params (n u64)) (eff (pure)) (ret u64)
  (body (return (mul n 2))))
(fn main (params) (eff (io)) (ret (tuple u64 u64))
  (body
    (let a (future u64) (async dobro 7))
    (let b (future u64) (async_delay 20 3))
    (return (await (async_join a b)))))
```

Futures are reusable. Each wait repeats the execution and its effects.
Functions with `await` in the body can suspend in expressions, conditions and
loops. Synchronous operations continue executing in
blocking threads. Fully synchronous calls have a limit of 16
async executions at the same time. The wait is not available with
shared fuel. Contracts, limits and reduction steps require
pure expressions. Suspended expressions whose type cannot be inferred
still return E5045.

## 33. Loan closure

`(do (end_borrow q))` closes an active local loan within the scope of the function.
After closure, the name q cannot be used and the owner recovers
the corresponding permission. Multiple shared loans need
to be closed individually. The verifier rejects closures
duplicates and terminations within branches or links.

A pure function without contracts can return a `borrow_ro` view or
`borrow_rw` of a pointer parameter. All returns must borrow
the same parameter and preserve region, alignment, and type of the element.
The caller associates the view with a variable and maintains the borrowed
until it terminates. The native backend supports these views in
the subset of memory that compiles. The model continues lexical and covers
slices and arrays. General references to values and lifetime inference
are still not available.

## 34. Executables and WASI

`axion native file.ax function executable` links a Linux executable
to an entry with no parameters. Direct compilation accepts return u64, i64
or bool. The built-in runtime accepts other types. The command does not overwrite
the destination. The lower byte of the integer return is the
output code for integer returns. The Cranelift backend complies with the numeric subset and the
C backend adds scalar functions, strings, contracts, console,
arguments, environment, files, JSON and persistent JSON database. JSON requires
`libjson-c.so.5` in the compilation and execution system. The native database uses
the JSON format of the runtime and its own lock file. Concurrent writes
with other runtimes are not coordinated by this lock.
When direct compilation does not cover the function, the command generates an executable
`embedded-runtime` with the embedded runtime. This path executes the selected function
without needing the sources or an installation of AXION. The CLI output
identifies the backend. For composite returns, the result is emitted in JSON.

`axion wasi file.ax function output.wasm` generates a WASI Preview 1
command with exports `_start` and `memory`. The input function does not receive parameters
and returns u64, i64 or bool. The converted value to i32 is passed to
`proc_exit`. In addition to scalar operations, the command accepts strings,
concatenation, Unicode length, u64 conversion, console, arguments
and environment query. The backend uses limited linear memory to 16 MiB.
Text files support `fs_read`, `fs_write`, `fs_exists` and `fs_delete`
with paths relative to the first opened directory (descriptor 3). JSON, network
and collections are not yet supported in WASI. The destination file must be new.

## 35. Data architecture

CBOR is the binary format recommended as the standard for new internal flows.
The interoperable model is JSON. The pure builtins `json_to_cbor`,
`cbor_to_json`, `schema_validate`, `schema_info`, `schema_encode`,
`schema_decode`, `schema_migrate`, `compact_encode`, `compact_decode`,
`compact_encode_batch` and `compact_decode_batch` return `(result T json)`.
The error contains `code`, `message` and `span`. The previous builtins
`cbor_encode` and `cbor_decode` remain available.

JSON schemas declare `name`, `version` and `fields`. Each field declares
`name`, `type` and optionally `optional`. Types include `str`, `bool`,
`u64`, `i64`, `f64`, `bytes`, lists and nested structures. The compact text
uses the prefix `Nome@version#fingerprint:` and fields in the order of the schema.
The typed CBOR envelope is `[name, version, fingerprint, mapa]`, with positions
of fields such as integer keys and native bytes for the type `bytes`.
The BLAKE3 fingerprint covers the normalized schema and its field order.
Decoders reject incompatible schemas. Data without
fingerprint requires explicit conversion with the original reliable schema.
Migration between versions preserves values and rejects type changes.
The JSON parser rejects duplicate keys. The document
[Data in AXION](https://github.com/build-source/axion/blob/main/docs/AXION_DATA.md) describes escapes, limits, migration,
commands and measurements. MCP remains JSON-RPC. The crate axion-data offers
`CompiledSchema` reusable and `CborSequenceReader` for RFC 8742 sequences.
