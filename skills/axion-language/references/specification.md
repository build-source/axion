# Official Specification of the AXION Language (v0.5)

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

The expression grammar is structural. The arity and types of the operators are validated by the verifier. In particular, `match` contains cases in the form `(case Variante name expression)`.

No more than 64 parentheses can be open at the same time. Exceeding this limit generates `E1013`. A more deeply nested expression should be split with `let`, as in the ANF form.

Decimal integers from 0 through 18446744073709551615 are accepted. Values above the signed 64-bit maximum have type `u64` and require an explicit cast to convert to another integer type. Negative literals must fit in `i64`. Out-of-range literals produce E0003.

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

The `QF_BV` mode uses 64-bit bitvectors. The `QF_LIA` mode uses bounded integers and modular reduction operations to represent the same arithmetic. Multiplication in `QF_LIA` requires a literal operand. `mod` requires a positive divisor and uses signed remainder for `i64`. Dynamic divisors are checked at runtime. Both verification modes and contracts accept dynamic divisors when positivity can be proved under the applicable guards. QF_LIA uses finite cases for small ranges or a fixed-width binary remainder encoding with linear operations. Complex proofs may reach the solver timeout and fail verification.

The verifier derives from the structure of the loop that the index is greater than or equal to the start. For literal steps, it also derives that the distance to the start is a multiple of the step. In `QF_BV`, this second fact is used only when the step is a power of two. The invariant is optional.

Each `load`, `load_proved`, `vload_proved` and `store` generates the obligation `memory_bounds`, which requires all elements accessed within the length of the slice. In a matrix, the obligation has a limit for each index. Each call generates the obligation `call_precondition` with the arguments substituted in the pre-condition of the called function. The result of a call is arbitrary.

A slice is modeled by address and length. The conditions checked by the native ABI on entry are hypotheses and include alignment, absence of overflow of the range, and separation of slices `rw`. `(disjoint r s)` means that the byte ranges do not overlap or that one of them is empty.

In `reduce`, each term is checked for an arbitrary index of the range and the sum is an arbitrary value.

Scalar reads from immutable input slices or matrices are related when their addresses, dimensions and indices match. The verifier retains the first 64 such reads for this purpose. Up to 64 recent stores to the same slice are related to subsequent loads in a straight-line block. Calls and control-flow boundaries discard this history. Other writable slice contents remain arbitrary in the proof. QF_BV models vector splats, loads, fused multiply-add and both reduction orders. QF_LIA also models integer vector lanes, loads and reductions. Floating-point vector arithmetic remains conservative in QF_LIA. Scalar f32/f64 comparisons follow IEEE-754 ordering, including NaNs and signed zeros. Scalar floating-point add, sub, mul, div, sqrt and fma are modeled with IEEE-754 rounding in QF_BV. NaN payloads remain arbitrary. QF_BV also models numeric casts, including saturating float-to-integer conversion. QF_LIA floating arithmetic and casts remain conservative. Acyclic boxed values are modeled by their contents. Recursive types remain unsupported. Contracts may use modeled scalar float operations. Collection membership and length can be modeled, while unsupported reads and calls are rejected. An approval guarantees the modeled contracts, loops and memory limits, and does not guarantee the numerical correctness of floating-point arithmetic.

Types and operations outside of this subset generate an unsupported-resource diagnostic (for example, domain rules pure on `u64`/`i64`/`bool` are checked directly while handlers of `io`/`json`/`str`/`http` are validated by `axion-typeck` and executable tests). Flattened scalar `struct`/`affine_struct` and `Type::Tuple` values (`RefStep::Field | TupleIndex`, `Shape::Tuple`, `Value::Tuple` covering 1-element, multi-element, nested, and struct↔tuple layouts; empty tuples rejected with `E3002`; `new`, `field`, `with`, `move`, `select`, `post`, counterexamples, and `prove_while_progress` `scalar_leaves`) are encoded without `declare-datatype` so they verify in both `QF_BV` and `QF_LIA`. `axion-verify` supports local and interprocedural `Type::Ref` parameters (`ro`/`rw`, scalar, flattened scalar structs, and fixed-layout tuples; synthetic `@ref:{name}` roots, `post_env`+`post_refs` entry snapshot semantics for `(deref r)` in `post`, left-to-right call args, defensive `ref_paths_overlap` disjointness `E3002`, `f.pre` checked with swapped `refs`/`call_regions`, `f.post` assumed against pre-call callee env while havocing only `Rw` pointees conservatively via transitive `fn_may_mutate_rw_param`, void user calls in `Stmt::Do`/`(let _ void ...)`, multiple `(let _ T ...)` discards without shadowing, `assigned()`/`assigned_expr` recursing into `deref_set` target and `Rw`-ref args across loops/branches/expressions, `resolve_ref_root(module, ...)`, NLL-compatible `invalidate_synth_refs`, and `If` guarded branch path facts). `axion-verify` also supports `Type::Ref`-returning functions (`ro`/`rw`) with `supported_return_type`, `ReturnExpect`, entry-snapshot `@ref:param` vs return-time `@ref:result` in `post`, `RefReturnSummary { Exact, Origins }`, `infer_ref_return_summary` (depth 128 + cycle guard; conditional `Rw` origins support guarded writes and conservative writeback across calls. All possible origins remain borrowed. Aliases affected by a write are invalidated), `resolve_ref_alias_mut`, `hint_ref_shape`, and `Verifier::call_ref`, while rejecting dangling local/composite/`Frac`/nested/tail-recursive ref returns, ref-returning calls in contracts, `Permission::Frac`, nested refs, `Enum`/`Option`/`Result`/`match`/`try_let`, `rw`-ref calls in `and`/`or` `args[1..]` or `while.cond`, and unsupported `Drop` fields with `E3002` (fail-closed). Flattened enum encoding (no `declare-datatype`, works in both `QF_BV` and `QF_LIA`) supports `Option` (`0=Some, 1=None`), `Result` (`0=Ok, 1=Err`), and named `Enum` (`0..n-1`) via `EnumKind { Option, Result, Named(String) }`, `Shape::Enum`, and `Value::Enum`, rejecting empty enums and duplicate variant names (`E3002`). `tag_variants` supplies human-readable variant names in counterexamples, `default_value` fills inactive slots, conditional `eq_constraints` (`(=> (= ta i) ...)`) prevent inactive payloads from over-constraining `break`/`merge_loop_exits`, and `prove_while_progress` flattens enum `scalar_leaves`. Constructors (`some`/`none`/`ok`/`err`/`variant`), `hint_shape_in` (virtual arm payload bindings for `Option<i64>`), exhaustive canonically sorted `parse_match_arms`, `eval_match_value` (contract and statement modes with saved/restored `slices`/`refs`, N-way `merge_if_value`, `invalidate_synth_refs`, branch-guarded path facts), `eval_void_expr`/`eval_match_void` (`Stmt::Do` and `let _ void`), and `assigned_expr`/`expr_has_rw_ref_call`/`expr_mutates` cover `match` and `deref_set` (`infer_ref_return_summary::walk_stmts` rejects `TryLet`). `Stmt::TryLet` checks `self.function.post` on the `Err` branch (`result` uses `ret_ok_shape`) and binds `ok_payload` on the `Ok` branch. Pure, `Drop` structs and enums (`TypeDecl::Struct`/`TypeDecl::Enum` passing `shape_of_type`, valid `drop(self: T) -> void`, `eff (pure)`, `pre == None`) are accepted with implicit `Drop` edges added to `recursive_components` (`collect_drop_fns_for_type` recursing into `Type::Tuple`/`Option`/`Result`/`Enum`, and `stmt_drops` traversing constructors and `match` scrutinees/arms for `E3008` cycle detection); unsupported `Drop` fields remain rejected with `E3002`. The verifier also checks supported destructor preconditions and models I/O effects conservatively. An unknown result from the solver or an execution failure prevents the approval.

## 7. Types, regions and lexical loans

The verifier resolves scalar, vector and pure call operations by signature. Reserved names for internal operations are rejected. Direct call cycles are accepted with runtime depth limits for non-tail calls. Dynamic trait calls are bounded on recursive paths. Recursive function values, spawned tasks, lazy asynchronous calls and implicit destruction use bounded execution depth. Calls accept value arguments (scalars, `str`, `json`, `(list T)`, `(map T)`) and pointer arguments `ro` or `rw` for slices or matrices, with return value. The pointer argument must be an available variable, with compatible permission, sufficient alignment and dimensions matching the length arguments. To pass a `rw` owner to a `ro` parameter, create a `borrow_ro` loan before. Exclusive arguments cannot have active loans or share region with another pointer argument of the call. The ABI checks overlap of exclusive ranges on the function's entry. The call's preconditions must be checked during execution or proven before eliminating the check.

A pointer can be transferred with `(let q <type> (move p))`. After the transfer, `p` becomes unavailable. A loan uses `(borrow_ro p)` or `(borrow_rw p)` during the initialization of a pointer-type variable. The destination type preserves region, alignment, and type of the element. Read-only loans can coexist. An exclusive loan requires permission `rw` and blocks access by the owner. An owner with shared loans cannot be written or transferred. Local loans cannot be moved. They may be reborrowed with compatible permissions. A parent loan remains live until its descendants end, and an exclusive reborrow blocks access through its parent. Pure functions can return views of parameters under the conditions of section 33. A loan ends after the last statement in its declaration block that mentions it (with branch-aware NLL borrow release across `if`/`else`), or at explicit termination where supported. A mention inside a loop keeps the loan live through the enclosing loop. Moves of values created within an iteration are allowed. Moves of values captured by a loop and pointer reassignment are conservatively rejected.

For value parameters and bindings, `(move x)` works in arbitrary expression
positions (nested calls, builtins, constructors, closures, `try_let`, `match`
arms, and conditions) with left-to-right linearity checking. A transferred
binding may be initialized again with `set`, including branch-aware definite
reinitialization across `if`; reading it before initialization is rejected.
Non-fallthrough `break`/`continue` paths and loop `return` moves are tracked
explicitly. Implicit value copies remain allowed for general value types for
backward compatibility; opt-in non-`Copy` nominal types (`affine_struct` /
`affine_enum`) and `Drop` types are move-only as described in section 15.

Value borrows and interprocedural lifetimes use `(ref (reg <lt>) (ro|rw) <type>)`.
`Permission::Frac`, `Type::Void`, `Slice`, and `Mat` inner types are rejected
with `E2007`, and `Type::Ref` is forbidden inside containers, aggregates,
nominal types, and closures (`E2007`). Supported builtins are
`(ref_ro <place>)`, `(ref_rw <place>)`, `(deref <ref>)`,
`(deref_set <rw_ref> <val>)`, `(ref_field <ref> <field>)`, and
`(ref_tuple_get <ref> <idx>)`; explicit termination reuses
`(do (end_borrow r))`. Loans for `Type::Ref` are path-aware (`FieldStep` paths
tracked in a multiset `active_loans`): disjoint field and tuple borrows (such as
`(ref_rw (field p x))` and `(ref_rw (field p y))`, nested `r.origin.x` /
`r.origin.y`, disjoint `tuple_get`, disjoint `ref_field` reborrows from
`rp: (ref (reg a) (rw) Point)`, and passing two disjoint `rw` refs to a 2-arg
helper such as `swap`) are accepted, and reading a disjoint sibling field while
one field is `ref_rw`-borrowed is allowed. Overlapping prefix paths (`p` vs
`p.x`, duplicate `p.x`, `(deref rp)`/`(deref_set rp ...)` while `rp.x` is
borrowed, `set p`, or moving a borrowed field) fail with `E2010`.
Statement-boundary NLL and branch-aware `if`/`else` loan release handle
path-aware loans automatically. `ro` references are `Copy`; `rw` references are
move-only (and may be reborrowed via `ref_ro`/`ref_rw`). Borrow conflicts and
use-after-move fail with `E2010`. Functions returning `(ref (reg L) ...)` must
derive the returned reference exclusively from input `(ref (reg L) ...)`
parameters: returning a dangling local reference or a multi-origin `rw`
reference fails with `E2010`, while an `ro` return keeps all origin bindings
borrowed in the caller until the returned reference ends. In the interpreter,
`Type::Ref` uses `Arc<RwLock<Value>>` (`Send + Sync`) with deep-snapshot
isolation for `post_env`. Native C (managed GC and `--no-gc`) lowers
`Type::Ref` and all ref builtins using strict-aliasing-safe `AxRef`
(`typedef void *AxRef;`, `memcpy` loads/stores), lazy COW path-unsharing
(`AxRecord.shared` + `ax_unshare_k{id}` preserving disjoint borrows and
isolating value copies), `AX_ROOT` interior-pointer rooting in managed GC,
`--no-gc` `ax_scope_sweep` marking `*r`/`rw_ref_params`/loop-mutated outer
refs/`Stmt::Reduce`, `Drop` on `deref_set` overwrite (new value written before
dropping old), and `post` snapshot isolation. Acyclic, non-`Drop`, scalar or
inline-struct `TypeDecl::Struct` types with C-padded size `<= 24` bytes are
stored unboxed inline inside `AxCell.raw[3]` (`sizeof(AxCell) == 24` on 64-bit,
`typedef struct { ... } AxStruct_{id};` with `_Static_assert`, `uint8_t _empty;`
for 0-field structs, and topological `memcpy`-based `ax_pack_s{id}` /
`ax_unpack_s{id}`), with `needs_mark = false`, `is_record = false`, zero
`AX_ROOT` / `AxRecord.shared` / `ax_unshare_k`, and direct `&local_slot` /
`offsetof` references. Cranelift lowers `Type::Ref` on non-entry functions
(`Ro|Rw`, scalar, `qualify_struct`, and fixed-layout `qualify_tuple` inner
types, `type_words = 1`, `dyn_call` extra args/return, and `ref_tuple_get` with
`E5006` on invalid/OOB index), WASI lowers `Type::Ref` (`Ro|Rw` in
`wasi_supported_type_inner`, including `ref_tuple_get`, with
`wasi_records::clone_record()` and 5-boundary type-directed deep clones;
non-WASI WASM and WASI entry functions still reject `Type::Ref`; the Cranelift aggregate API accepts independently staged reference arguments and returns validated owned snapshots), and
`axion-verify` supports `Type::Tuple`, `ref_tuple_get`, local/interprocedural
`Type::Ref` parameters, `Type::Ref`-returning functions (`ro`/`rw`,
`RefReturnSummary { Exact, Origins }`, conservative `fn_may_mutate_rw_param`,
entry-snapshot `@ref:param` vs return-time `@ref:result` in `post`), flat
`Option`/`Result`/`Enum` ADTs, `match`, `Stmt::TryLet`, and supported `Drop` structs and enums recursing through
`Type::Tuple`/`Option`/`Result`/`Enum` for `E3008`
(empty tuples, empty enums, duplicate variant names,
dangling/composite/`Frac`/nested/tail-recursive ref returns,
unsupported `Rw` origins, ref-returning calls in contracts, and unsupported reference or recursively shaped `Drop` fields remain
rejected with `E3002`).

Task handles `(task T)` are affine move-only values: `task_await` consumes
the handle, whereas `task_cancel` observes it without consuming (so
`(do (task_cancel job)) (return (task_await job))` is valid). Implicitly
copying a `(task T)` handle is rejected with `E2010`, while discarding an
unawaited task handle remains valid per section 17. `Future`, `Channel`,
`Cell`, and `AtomicU64` retain their existing copy/handle semantics.

Partial field moves are supported via `(move (field x a))` and
`(move (tuple_get t 0))`, including nested paths. After moving a field or
element, unmoved sibling fields remain readable, while reading a moved or
partially-moved value or moving the same path again is rejected with `E2010`.
`(with x f new_val)` rebuilds a struct when only field `f` was moved, and
`set` fully reinitializes a moved or partially-moved binding (with
branch/`match` union joins of moved field sets). The old value of a replaced destructible field is dropped after the replacement is evaluated. A moved-out field has no remaining drop obligation.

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
- `(mod a b)` calculates the integer remainder with a positive divisor (`u64` or `i64`).
- `(fma a b c)` calculates `a * b + c` with a single rounding.
- `(div a b)` calculates the floating-point quotient.
- `(sqrt a)` calculates the square root.

`fma`, `div` and `sqrt` follow the IEEE 754 standard and accept only `f32` or `f64`, with the same type in all operands. Floating-point division by zero results in infinity or NaN and the square root of a negative number results in NaN. On x86_64 hosts where runtime feature detection reports `fma`, both `axion-cranelift` (`fma_f32`/`fma_f64`) and `axion-runtime` (`fma_f32_hw`/`fma_f64_hw`) dispatch to hardware `_mm_fmadd_ss`/`_mm_fmadd_sd` intrinsics to guarantee single rounding even in unoptimized debug builds (avoiding the MinGW-w64 `fma`/`fmaf` misrounding bug).

### Comparison, selection and conversions

- `(eq a b)` and `(ne a b)` accept values of the same type: numeric, `bool`, `str` or `json`.
- `(select condição a b)` evaluates the three operands and returns `a` when the condition is true, or `b` if false. The alternatives have the same comparable type by equality: numeric, `bool`, `str` or `json`.
- `(min a b)` and `(max a b)` receive scalar numeric values of the same type. They use strict comparison and choose the second operand when the comparison is false, including in ties and comparisons with NaN.
- `(abs a)` preserves the type. For `u64` it is the identity. For `i64`, the minimum representable remains the same by wraparound. For floats, the sign is removed.
- `(cast type value)` converts between `u64`, `i64`, `f32` and `f64`. Between 64-bit integers, it preserves the bits. Conversions from float to integer truncate toward zero and saturate at the destination limits, with NaN converted to zero. Conversions to float follow the precision of the destination.

The SMT verifier models integer conversions exactly. QF_BV models floating conversions with round-to-nearest-even or saturating truncation toward zero, including NaN to zero for integer destinations. QF_LIA treats floating conversions as arbitrary in bodies and rejects them in contracts.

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
| Mathematics and comparison | `add`, `sub`, `mul`, `idiv(a,b)->u64\|i64`, `mod(a,b)->u64\|i64`, `eq`, `ne`, `lt`, `le`, `gt`, `ge`, `and`, `or`, `not`, `select(c,a,b)`, `min`, `max`, `abs`, `cast(ty,x)`, `fma`, `div`, `sqrt` |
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

`(break)` ends the innermost loop. `(continue)` advances to the next iteration. Both are valid within `loop` and `while`; outside of them they generate E2017. The SMT checker tracks their separate exit and back-edge paths for supported integer expressions.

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
Use `(infer identity value)` to specialize from typed arguments. Calls with known return types, nested inferred calls, function references and supported scalar expressions can also supply argument types. The compiler reuses identical specializations and accepts up to 256 inferred instances per file. Each instance is limited to 4,096 type nodes and depth 64. All type parameters must be determined by the arguments. Ambiguous literals and expressions must first be bound to typed variables. Constant parameters and recursively generic types are not supported.
Generic declarations are local to the file.

Traits describe pure methods. `(trait Described (describe (types Self) str))`
and `(impl Described Event (describe describe_event))` allow
`(dispatch Described Event describe event)`. The implementation points to a
function with a compatible signature. The dispatch is resolved during source analysis.
Trait objects are also available in section 21.

Traits can declare associated types with `(assoc Item)`. An implementation
defines the type with `(assoc Item u64)`. In trait methods, `(assoc Item)`
refers to the implementation's type. Use `(project Source Counter Item)`
in a concrete signature.

A generic function can declare `(generic (types T) (bounds (T Source)) (fn ...))`.
Explicit and inferred specializations require the trait implementation.
Within the generic body, `(dispatch Source T read value)` is resolved during
specialization. `(project Source T Item)` can also appear in generic function
types. Dynamic trait objects with explicit `(assoc Item Type)` bindings are
described in section 21.

`(tuple u64 str)` is built with `(tuple 1 "a")` and accessed by
`(tuple_get pair 0)`, with literal index. Short integers are types of
interpreter value, with modular arithmetic on the declared width.
Use `(cast i32 x)` for explicit conversion. Native and SMT support for these
types is still limited.

Opt-in non-`Copy` nominal types are declared with `(affine_struct Name (f T) ...)`
and `(affine_enum Name (V T?) ...)`, marking them move-only (`affine: bool`,
included in the type hash only when `true` for hash stability). Existing
`struct`, `enum`, `str`, `list`, and `map` remain copyable by default to
preserve `stdlib` compatibility. A recursive cycle-guarded `is_non_copy` check
propagates across `Struct`, `Enum`, `Tuple`, `Option`, `Result`, `List`, `Map`,
and `Boxed`; dynamically dispatched types with a matching `Drop` implementation are also move-only. Implicitly copying a non-`Copy` value fails with `E2010` (requiring
`(move x)` or `ref_ro`/`ref_rw`). Non-`Copy` elements are forbidden in `list`,
`map`, `box`, `cell`, and `channel`. `dyn_new` also accepts nominal types with direct or nested `Drop` implementations.

The built-in `Drop` trait defines destructor signature `(drop (types Self) void)`
and is implemented via `(impl Drop MyType (drop my_drop_fn))`. `Drop` is
restricted to nominal `Struct`/`Enum` types and is unique per type (`E2020`).
Any `Drop` type is automatically non-`Copy`. Destructor functions may declare
`(eff (pure))` or `(eff (io))`; any function owning or dropping a `Drop` type
(directly or transitively) must declare all non-`pure` effects of its
destructor (`E2001`). Partial moves out of `Drop` types are rejected (`E2010`,
analogous to Rust `E0509`). Implicit destructor edges participate in recursion analysis and are bounded at execution. Inside `my_drop_fn(self: T)`, `self` does not
re-invoke its own destructor (only its drop-carrying fields are dropped on exit).
Destructors run in deterministic LIFO order across block exit, `return`,
`try_let` `Err`, `break`/`continue`, `set`/`deref_set` overwrite (RHS/new value written before dropping the old
value), `_`/`do` discard, `match` arm exit, and tail calls in the
interpreter (`axion-runtime`), native C (managed GC and `--no-gc`, allowing
deterministic-valid `Drop` impls), and WASI Preview 1 (transitive
`(drop_fn_idx, drop_fields_fn_idx)` helpers and LIFO `drop_scopes`; non-WASI
WASM supports pure `Drop` in fixed-layout values with restricted moves). Fields and items drop in reverse declaration
order. `axion-verify` accepts supported `Drop` structs and enums
(`validate_drop_impls` allowing `TypeDecl::Enum`, `collect_drop_fns_for_type`
recursing into `Type::Tuple`/`Option`/`Result`/`Enum`, `stmt_drops` traversing
constructors and `match` scrutinees/arms, implicit `Drop` edges for `E3008`
cycle detection). It checks destructor preconditions at each drop and verifies
modeled destructor bodies independently. Unsupported effects and field types
are rejected with `E3002`. In Cranelift, `collect_drop_impls` replaces
`collect_drop_types` and pure `Drop` destructors execute in deterministic LIFO
order (`DropFlagTree`, `DropEntry`, `drop_scopes`, `LoopTarget.scope_depth`,
`emit_drop_raw_words` in reverse field/element order with tagged dispatch and
immediate non-zero status propagation) across all 12 drop sites including
repeated `let _`, `TryLet` `Err`, `Set` RHS-first and self-move, `deref_set`,
`Stmt::Do`, `Return`, `If`, `While`/`Loop`/`Break`/`Continue`, `match` arm
scopes, and lazy CFG `select`; Cranelift still rejects `(eff (io))` `Drop`
(`validate`) and non-pure `Drop` in Cranelift `dyn_new` with `E5002`,
and bounds recursive calls in destruction paths with `E5015` when the depth limit is reached. `JitCache` (`cache_metadata.rs`)
collects `Drop` destructor names from `params` (skipping top-level drop on
param 0 of its own `Drop::drop`), `ret`, `Let`/`TryLet`, and `new`/`variant` so
editing a `Drop::drop` body invalidates cached `CompiledFunction` entries.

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
verifiable fragment. The C backend checks postconditions at runtime. The coverage of Cranelift depends on the compiled subset. Cranelift supports observational snapshots of fixed-layout values with `Drop` without destroying contract snapshots. Direct or mutual recursive calls in return position use a trampoline.
Direct non-tail calls and calls with pending postconditions are permitted. Non-tail call depth is bounded at runtime. Lazy asynchronous calls, function values, spawned tasks and implicit destruction may participate in recursive cycles, subject to backend depth and task limits.
Recursion cycle analysis tracks calls through `dyn_call` (via
resolved implementor targets in `dyn_call_targets`) as well as non-tail return
builtins (`parallel_map`, `task_spawn_io`, `async`, `fnref`, and `capture`);
`dyn_new` does not create recursion edges. Move and loan checking tracks `while`
loop entries before condition evaluation, re-checks the target root after
evaluating the value expression on the `with` partial-move fast path, and
threads move mode through `resolve_ptr_arg`.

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
Task handles `(task T)` are affine move-only values: `(task_await job)`
consumes the handle (marking it moved so it can only be awaited once per task),
and `(task_cancel job)` requests cooperative cancellation while observing the
handle without consuming it (so `(do (task_cancel job)) (return (task_await job))`
is valid). Implicitly copying a `(task T)` handle is rejected with `E2010`. Handles can be moved
through function parameters, results and block assignments. They cannot be
implicitly copied or stored in collections.
Discarding an unawaited task handle remains valid: when releasing the last
handle, the runtime requests cancellation and waits for the thread. `Future`,
`Channel`, `Cell`, and `AtomicU64` remain unchanged. External
blocking operations can delay completion. Tasks and futures share the
invocation's fuel budget when limits are enabled. Fuel-limited tasks have
a concurrency limit of 64. Waiting on an empty channel and asynchronous
delays consume budget in 20 ms intervals. Futures with `await` use the Tokio executor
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
is limited to 4 MiB in capture. The host must set `AXION_ALLOW_PROCESS=1`.
On Unix, execution and pipe draining have a 15-second deadline. On timeout the
process group is terminated and E5042 is returned. Other platforms currently
return E5042 for this operation.

`(http_request método url corpo)` requires io and returns JSON with status and body.
Accepts HTTP and HTTPS, without redirection or environment proxies, with a
15-second timeout and a limit of 4 MiB. Resolved non-public destinations are
denied by default. The host may explicitly allow them with
`AXION_HTTP_ALLOW_PRIVATE=1`. The body is UTF-8 text. Transport errors generate
structured diagnostics.

`(ffi_call biblioteca símbolo palavras)` requires `(eff (io) (ffi))` and receives
`(list u64)`. Returns JSON with status and word. Use only native
reliable libraries with a symbol that implements exactly
`int32_t symbol(const uint64_t *args, uint64_t *result)`. The list must have
the expected quantity by the function. The library cannot retain the pointers.
Loading incompatible native code may terminate the process or corrupt
memory. The API does not infer C signatures, size, or structure layout.
The host must set `AXION_ALLOW_FFI=1` before using FFI. Disabled host capabilities
produce E5047. These switches do not provide a sandbox for untrusted code.

`axion sandbox-run file.ax [--read-only path ...] [-- args...]` requires
an operating-system sandbox. Linux uses Bubblewrap with isolated namespaces
and read-only mounts. Windows uses an AppContainer without network capabilities
and a Job Object. The source and explicitly supplied files are copied into a
read-only staging directory on Windows. Additional Windows inputs must be files
under the source directory, or DLLs staged at the root. Supply required DLLs
explicitly. Both platforms limit output, memory and elapsed time. Linux also
limits CPU time. Windows AppContainers may access resources whose ACLs already
grant access to the package or its SID. Cleanup after abrupt host termination
is best effort. Unsupported systems fail without direct execution.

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

`(dyn Labelled)` represents a trait object. For traits with associated types,
use `(dyn Trait (assoc Item Type)...)`; bindings are canonicalized in sorted
order by associated type name for parsing, emission, hashing, equality, and
type inference. Duplicate, unknown, missing, or non-concrete associated type
bindings are rejected with `E2020`. Each method must receive `Self` as the
first parameter and cannot use `Self` in the other parameters or in the return;
object-safety checks also inspect nested `(dyn ...)` bindings. The
implementations must point to pure functions. `(dyn_new Labelled Event event)`
packages a concrete value (including compound concrete types) and infers the
canonical associated type bindings from the matching `impl`.
`(dyn_call object label)` selects the implementation at runtime, substituting
associated types in parameters and return type. Additional arguments come after
the method name. Trait method signatures are validated even for traits with no
`impl`s yet (`validate_trait_type`, including recursive `Type::Projection`
traversal in `contains_self`, `replace_trait_types`, and `associated_items`).
`(assoc ...)` is rejected outside trait method signatures (`E1010`). Reserved
type names (`Self`, `bigint`, `atomic_u64`, scalar/narrow primitives, `str`, and
`json`) cannot be redeclared as nominal or alias names
(`is_reserved_type_name`). Type definitions obey nesting and node budgets
(`MAX_NESTING = 64`, `MAX_TYPE_NODES = 4096`), generic function specialization
enforces type-size budgets (`E1019`), and duplicate `specialize` declarations or
instance-name collisions are rejected (`E1018`). Trait objects execute in the interpreter (`axion-runtime`) and
in the native C backend via unboxed value `AxDyn`
(`{ AxCell value; const AxDynVtable *vtable; }`, boxed via `ax_dyn_box` only
inside `AxCell.p`) and typed direct vtable function pointers
(`typedef void (*AxDynFn)(void);`, passing `AxCell` payload as 3 register
`uint64_t` arguments `raw[0..3]` with `AX_ROOT(self)` in `ax_dyn_fn{id}`) in
both managed GC and `--no-gc` deterministic modes (validated differentially and
with ASan/UBSan). Cranelift also supports allocation-free, SSA register-promoted fixed-layout
native value `struct`s and `Type::Tuple` (`TupleLayout`, `qualify_tuple` for
1-element, multi-element, nested, and struct↔tuple layouts; empty tuples and
entry params/returns rejected with `E5002`; cycle detection; `ref_tuple_get`
with `E5006` on invalid/OOB index; `store_to_ref` for `Type::Tuple`; capped at
`MAX_STRUCT_WORDS = 64`) on non-entry helpers and locals (`new`, `field`,
`with`, `select`, `let`, `set`, `return`, `move`; entry functions remain
scalar/slice ABI). Cranelift also lowers fixed-layout ADTs (`Option`, `Result`,
`Enum`) via `TaggedLayout` (`Option`: None=0/Some=1, `Result`: Err=0/Ok=1,
`Enum`: 0..n-1; raw `I64` bit-patterns / `ScalarType::U64` when embedded;
zero-filled trailing payload words; capped at `MAX_STRUCT_WORDS = 64`; empty
enums, cycles, and `is_entry == true` ADTs rejected with `E5002`),
`SlotKind::Tagged`, `CallValue::Tagged`, `tagged_locals` retained at all scope
exits, `some`/`none`/`ok`/`err`/`variant`, lazy CFG exhaustive `match`
(returning Scalar/Struct/Tuple/Tagged/Ref/Dyn/Void; virtual arm binding
inference; borrowed arm bindings), size-safe `Stmt::TryLet` (zero-filled `Err`
early return into `self.out`), `select`, and `Ref` projections. Pure `Drop`
structs and enums run deterministic LIFO destructors (`collect_drop_impls`,
`DropFlagTree`, `DropEntry`, `drop_scopes`, `LoopTarget.scope_depth`,
`emit_drop_raw_words`, lazy CFG `select`); `(eff (io))` `Drop` remain rejected with `E5002`, and bounds recursive calls in destruction paths with
`E5015` (`cache_metadata.rs` tracks `Drop` destructor dependencies so
`JitCache` invalidates on `Drop::drop` edits; `Lower::hint_in` no longer
guesses scalar arg types for known callees). On top of those
structs, tuples, and tagged ADTs, Cranelift lowers `dyn Trait` as an
inline fixed-width `1 + K` fat value `(vtable, payload[0..K])` over scalars,
native value structs, fixed-layout tuples (`DynConcrete::Tuple`), AND tagged
ADTs (`DynConcrete::Tagged`,
`K = max(1, max word_count(imp.for_type))`, capped at
`MAX_DYN_PAYLOAD_WORDS = 16`, zero stack pointers, zero heap allocation,
trampolines emitted only when `concrete_words < K && extra_words > 0`) in both
JIT and AOT `ObjectModule` (`.data.rel.ro`), including multi-method traits,
associated types, and `pre`/`fuel` status propagation; non-scalar structs (e.g.,
`str` fields) and `str`/`list` concrete types fall back cleanly to native C.
A vtable drop slot dispatches destructors in Cranelift and native C. Cranelift uses generated drop glue for nested pure destructors. A trait object is move-only when its concrete value has a direct or nested `Drop`. WASI also uses a vtable drop slot for direct and nested destructors. Non-WASI WASM rejects trait objects with `E5060`. `JitCache` hashes `traits`/`impls` and follows `dyn_new` to methods and destructors.
WASI also lowers `dyn Trait` via `TableSection` (`funcref`) and `call_indirect`
(see section 34); non-WASI WASM and generic SSA do not yet lower `dyn`. See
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

The `stdlib/src/math.ax` helpers `std_checked_{add,sub,mul,div}_{u64,i64}` return `(result T str)`. They report overflow and division by zero before performing the operation. Signed division also rejects the minimum integer divided by -1. Ordinary integer arithmetic retains its wrapping behavior.

## 29. Linear algebra of the standard library

`stdlib/src/linalg.ax` offers scalar product, sum and scaling of vectors,
transposition and multiplication of f64 matrices in row order. The functions
return Result and validate dimensions. The examples use persistent lists and
they are suitable for small matrices. For large kernels, consult the backend
numeric and the typed matrices of section 10.

## 30. WebAssembly

`axion wasm program.ax function output.wasm` generates a WebAssembly module
validated for the selected function. The export has the same name as the function.
The backend accepts pure scalar functions with runtime preconditions and
postconditions, direct calls, basic arithmetic, comparisons, if, while, break
and continue. Direct and mutual scalar recursion is limited to 64 active
calls in core WASM and WASI. The exported entry resets the counter after a trap. Pure cycles with fixed-layout
values are also supported when the module has no `Drop` implementation. References,
managed collections and effectful cycles remain outside this path.

Finite trees of scalar structs, tuples, options, results and enums use the
fixed-layout ABI. Multiword values are represented by i64 descriptors into
exported linear memory. The `__axion_alloc_words` export allocates words.
Pure nested destructors are supported with restricted moves and updates.
The memory is limited to 16 MiB. References, managed collections, trait
objects and I/O destructors remain unsupported in this ABI. Unsupported
instructions generate E5060.

u64 and i64 use the WebAssembly i64 type. In JavaScript, use BigInt and
`BigInt.asUintN(64, value)` to interpret u64 results. Bool uses i32
with values 0 and 1. f32 and f64 use the corresponding types. WASI Preview 1
is available through the separate `axion wasi` command.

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
async executions at the same time. Awaiting with fuel consumes the same
budget as the caller. Contracts, limits and reduction steps require
pure expressions. Suspended expressions whose type cannot be inferred
still return E5045.

## 33. Loan closure

`(do (end_borrow q))` closes an active local loan (pointer borrow or
`Type::Ref` value borrow) within the scope of the function.
After closure, the name q cannot be used and the owner recovers
the corresponding permission. Multiple shared loans need
to be closed individually. The verifier rejects closures
duplicates and terminations within branches or links.

Pure view functions with `(eff (pure))` or `(eff (pure) (simd N))` and
optional `(pre ...)` preconditions (postconditions `(post ...)` remain
rejected) can return a `borrow_ro` or `borrow_rw` view of a pointer parameter,
including direct returns of local borrow aliases such as `(return v)`.
Returns may derive from multiple parameters with the same region, alignment
and element type. Local reborrows and calls to pure region-view functions—including
nested view calls passed as pointer arguments—propagate all possible origins
with recursive permission, origin, and disjointness checks. The caller keeps
every possible source borrowed until the view terminates. Exclusive returned
views require a single source. Cyclic origins, `local = (move p)` borrows, and
unknown origins are rejected. Last-use inference operates at statement
boundaries within the declaration block. The model covers slices and matrices. Value borrows `(ref (reg L) (ro|rw) T)`
follow the path-aware and interprocedural lifetime rules of section 7 (lowered
in the interpreter, native C GC/`--no-gc`, Cranelift non-entry functions
including `ref_tuple_get`, and WASI non-entry functions; `axion-verify`
supports `Type::Tuple`, `ref_tuple_get`, local/interprocedural `Type::Ref`
parameters, `Type::Ref`-returning functions (`ro`/`rw`, `RefReturnSummary`),
flat `Option`/`Result`/`Enum` ADTs, `match`, `Stmt::TryLet`, and supported `Drop` structs and enums recursing through
`Type::Tuple`/`Option`/`Result`/`Enum` while rejecting empty tuples, empty
enums, duplicate variant names, dangling/composite/`Frac`/nested/tail-recursive
ref returns, unsupported `Rw` origins, ref-returning calls in contracts, and unsupported `Drop` fields with
`E3002`; non-WASI WASM and WASI entry functions still reject `Type::Ref`; the Cranelift aggregate API accepts independently staged reference arguments and returns validated owned snapshots).

The verifier models primitive JSON constructors, type queries, conversions, symbolic lookups and updates. Dynamic parsing requires a validity proof. Symbolic serialization is conservatively abstracted, and bounded round trips retain the original value. It models string equality, Unicode scalar counts, concatenation, and observed prefix, suffix, and substring predicates. Other string transformations remain conservative. It guards mutations in short-circuit operands and loop conditions. For simple integer loop bounds it attempts to infer an invariant and proves it before use. It also relates bounded store histories across conditional branches.

Reference-valued `match` supports direct reference projections. Read-only and mutable branches may have multiple origins. The caller retains
all possible mutable loans. Calls and moves in reference match arms are currently
unsupported.

## 34. Executables and WASI

`axion native file.ax function executable` links a Linux executable
to an entry with no parameters. Direct compilation accepts return u64, i64
or bool. The built-in runtime accepts other types. The command does not overwrite
the destination. The lower byte of the integer return is the
output code for integer returns. The Cranelift backend complies with the numeric subset and the
C backend adds scalar functions, strings, contracts, console,
arguments, environment, files, JSON, persistent databases, structured results,
and native tasks with supported scalar and compound values. Native tasks
accept first-class function references or captures and use cooperative cancellation.
The C backend also supports boxed recursive values and reusable futures with
async calls, delays, joins and awaits. Native C supports deterministic
`Drop` destructors (GC and `--no-gc`) and lowers `Type::Ref` (and all ref
builtins) via strict-aliasing-safe `AxRef` (`typedef void *AxRef;`, `memcpy`),
lazy COW path-unsharing (`AxRecord.shared` + `ax_unshare_k{id}`), `AX_ROOT`
interior-pointer rooting in GC, `--no-gc` `ax_scope_sweep` marking, `Drop` on
`deref_set` overwrite (new value written before dropping old), and `post`
snapshot isolation. Acyclic, non-`Drop`, scalar/inline-struct structs with
C-padded size `<= 24` bytes are stored unboxed inline inside `AxCell.raw[3]`
(`sizeof(AxCell) == 24` on 64-bit, `AxStruct_{id}` with `ax_pack_s{id}` /
`ax_unpack_s{id}`, `owned_lists` using `ax_list_owned_cells_new()` `owned == 2`
for inline-struct elements). Owned `AxMap` instances (`v->owned != 0`, covering
`owned == 1` and `owned == 2`) maintain an O(1) FNV-1a open-addressing hash
index (`hcap`, `tombs`, `index`, `hashes`, `sorted`) with lazy deterministic
in-place heapsort (`ax_map_sort_owned`) called in
`ax_map_keys`/`ax_map_copy`/`ax_map_set`/`ax_map_del` (preserving the sorted
invariant and untouched `owned == 0` binary search), and unique `owned_maps`
updates use single-lookup RMW (`ax_map_get_mut`). `AxDyn` is an unboxed value
type (`{ AxCell value; const AxDynVtable *vtable; }`, boxed via `ax_dyn_box`
only inside `AxCell.p`, with `ax_dyn_ptr_mark` for mark sites) whose vtable
uses typed direct function pointers (`typedef void (*AxDynFn)(void);`, dead
`ax_dyn_call` removed) passing the `AxCell` payload as 3 register `uint64_t`
arguments (`raw[0..3]`) with `AX_ROOT(self)` in `ax_dyn_fn{id}`. Under
`--no-gc`, `AX_ROOT` is a no-op, `ax_since_gc` increments and manual `AxRoot`
cleanup blocks in `collections.c` are skipped under `AX_DETERMINISTIC`, an
`if (!ax_scope_is_empty(ax_frame))` fast path guards `ax_next_mark_epoch` +
`ax_mark_k*` + `ax_scope_sweep`, and deterministic leaf functions without
allocations or calls omit `ax_scope_mark`/`ax_scope_rewind`. `runtime.c`
guards `<unistd.h>` under `#ifdef _WIN32` (`<io.h>` + `#define unlink _unlink`)
and replaces `snprintf` in `ax_u64`/`ax_i64` with a fast `INT64_MIN`-safe
base-10 formatter, and Axion-namespaced threading primitives under
`#ifdef AX_THREADS` (a Win32 shim using `SRWLOCK`, `CONDITION_VARIABLE`,
`SleepConditionVariableSRW`, `GetTickCount64()`, `_beginthreadex`,
`WaitForSingleObject`/`CloseHandle`, and `Sleep`, plus POSIX `#else` inline
wrappers; `runtime.c`, `tasks.c`, `shared.c`, `collections.c`, and `json.c` no
longer call raw `pthread_*`/`clock_gettime`/`nanosleep`/`ETIMEDOUT` outside
`runtime.c`'s `#else` block), marking `ax_fuel_enabled` cold via
`__builtin_expect` in `ax_tick`. In `native_c`, `dyn_call` omits redundant
vtable null/bounds checks, a closed-world `allocation_free_fns` fixed-point
extends `allocation_free_iteration` to scalar/inline-struct `dyn_new`,
allocation-free `dyn_call`, direct calls, and `Type::DynTrait` locals/sets
(omitting `ax_scope_mark`/`ax_scope_is_empty` and gating unmetered loop
specialization on `!self.uses_tasks && !self.module_uses_tasks`), a static
call-graph DAG max-depth check (`<= 256`) emits `ax_tick()` without
`ax_enter()`/`ax_leave()` TLS depth on bounded DAGs, and small
(`f.body.len() <= 8`) non-entry `current_fn_alloc_free && current_fn_depth_bounded`
AST functions are emitted `static inline`. On Windows, Cranelift `link` falls back from MSVC `cl` (`NotFound`) to
`link_source` (`clang` or MinGW-w64 `gcc`, passing `entry.o` for GCC /
`entry.obj` for Clang), and native C linking prefers `clang` and falls back to
MinGW-w64 `gcc` (`-O0 -g3 -fno-omit-frame-pointer` without `.pdb` on debug,
`-O3` on release; `AX_THREADS`, `AX_JSON`, `AX_DB`, and `AX_FFI` are supported by the Windows C backend). In `axion-runtime`, HTTP responses use buffered single
`write_all` writes and RFC 7230 §6.6 `graceful_close` (`Shutdown::Write` plus
bounded 100 ms / 4 KiB drain after dropping `BufReader`) to avoid intermittent
Windows `WSAECONNRESET 10054` resets on close and 503 busy responses.
Native `--debug` supports multi-file
programs with `(import "...")`, mapping DWARF/PDB lines and locals (including
`try_let` locals) back to each source file via per-function escaped canonical
paths and per-line `#line` tracking (`Compiler::debug_line`). On Linux, this is
verified with `readelf --debug-dump=decodedline`, `readelf --debug-dump=info`,
and `gdb -batch` across imported sources (`base.ax`, `math.ax`, and `main.ax`).
The trusted word ABI is described in section 18. Native JSON uses a
self-contained C implementation. The native database uses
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
concatenation, Unicode length, u64 conversion, console, arguments,
environment query, immutable lists (including arbitrary-depth nested lists and
maps in both SSA and AST fallback paths, backed by the bounded 16 MiB linear
heap via `wasi_records.rs` `alloc_word`/`alloc_words`), and sorted immutable
string-keyed maps `(map T)` (`map_new`, `map_set`, `map_get`, `map_has`,
`map_del`, `map_keys`, and `map_len`). Supported list operations are `list_new`,
`list_len`, `list_get`, `list_push`, `list_set`, `list_prepend`, `list_remove`,
`list_concat`, `list_slice`, `list_reverse`, and `list_sort`. `list_sort`
remains restricted to `str` and numeric scalars (`u64`, `i64`, `f32`, `f64`).
`list_sort` uses an iterative in-place Heapsort; floating-point sorting uses
total-order comparison matching Rust `f32::total_cmp`/`f64::total_cmp`
(preserving `-0.0`, `+0.0`, `-Inf`, `+Inf`, and NaN payloads), and `(list str)`
sorting compares UTF-8 bytes lexicographically matching Rust `str::cmp`.
WASI SSA also supports `Option*`, `Result*`, `Tuple`, `TupleGet`, `try_let`,
`match`, `Select`, `Cast` (WebAssembly saturating `I64TruncSatF{32,64}{U,S}`),
`idiv` (wrapping `i64::MIN / -1`), and `mod` (trapping `b <= 0`). Each
list value is represented as a packed `i64` descriptor `(len << 32) | ptr`, with
an empty `list_new` represented as `0`. Each map value is represented as a
packed `i64` descriptor `(len << 32) | ptr` (`0` for empty `map_new`) pointing
to contiguous 16-byte `[key: i64, val: i64]` entries sorted ascending by
UTF-8 key bytes. Updates use immutable copy-on-write semantics that preserve
existing aliases. Bounds checks compare the full 64-bit unsigned index against
the length before narrowing to 32 bits, `list_slice` uses non-clamping bounds
traps, and `map_get` traps on missing or deleted keys. The backend uses linear
memory limited to 16 MiB and emits predictable `unreachable` traps on bounds
errors, missing map keys, invalid `mod` divisors, and heap OOM. Non-WASI WASM
rejects heap/composite types. Scalar integer division, remainder and numeric casts are supported. Text files support `fs_read`,
`fs_write`, `fs_exists` and `fs_delete` with paths relative to the first opened
directory (descriptor 3). Nominal `struct` and `enum` are supported in WASI
(both SSA via `lower_checked_function_with_context` and AST fallback, plus
nested inside `list`/`map`/`option`/`result`/`tuple`; 0-field `StructNew` emits
`0i64` with no allocation; `copy_with_word` handles `StructWith`). The AST
fallback `Lower` also covers `option`, `result`, `tuple`, `tuple_get`,
`select`, `cast`, `idiv`, `mod`, `try_let`, and `match` so they combine with
`println`, `json_*`, and `fs_*`. All 25 pure JSON builtins (`json_obj`,
`json_arr`, `json_null`, `json_from_*`, `json_parse`, `json_valid`,
`json_stringify`, `json_type`, `json_as_*`, `json_get`, `json_set`, `json_del`,
`json_has`, `json_push`, `json_at`, `json_len`, `json_keys`) plus `eq`/`ne` and
`select` on `Type::Json` are implemented in `wasi_json.rs` using a tagged
64-bit descriptor reusing `wasi_lists` and `wasi_maps` (strict RFC 8259 parser,
depth ≤ 48, duplicate-key and trailing-garbage rejection, Unicode scalar
`json_len`, surrogate pairs, and non-finite `f64` mapped to `null`). As a
known numeric caveat, `wasi_json::stringify_f64` formats 15 significant decimal
digits (not full Ryu/Dragonbox shortest-roundtrip), and `parse_number`
accumulates up to 18 significant decimal digits in `f64` (~1 ULP boundary caveat
on extreme subnormals or 17-digit values). Non-WASI WASM continues rejecting
`Type::Named`, `Type::Json`, `DynTrait`, and `Void`. WASI supports `dyn Trait`
via a `TableSection` (`funcref`), active `ElementSection`, and `call_indirect`
with uniform trampolines appended after the WASI helpers (base shifted to
`start_index + 66` once `wasi_records::clone_record()` occupies
`start_index + 65`), covering all WASI
concrete types (scalars, `str`, `list`, `map`, `struct`, `enum`, `json`, nested
`dyn` inside structs, multi-method out-of-order impls, associated types, `void`
trait methods via `do`/`let _ void`, `(list (dyn T))`, `(map (dyn T))`, and
helper pass/return); helpers passing, storing, or returning `DynTrait` remain
on SSA (`ValType::I64`). WASI also supports `Type::Ref` (`Ro|Rw` in
`wasi_supported_type_inner`) on non-entry functions with `LocalEntry { index,
abi, ty, is_cell }`, 5-boundary type-directed `emit_deep_clone`, `ref_ro`,
`ref_rw`, `ref_field`, `ref_tuple_get`, `deref`, `deref_set`, `end_borrow`,
generalized `move`, and `Stmt::Loop { inv: None, .. }` in `Lower::statements`;
non-WASI WASM and WASI entry functions continue rejecting `Type::Ref`. WASI
also supports deterministic LIFO `Drop` destructors (`drop_impls` collected
from `module.impls`, per-function SSA gated via `fn_uses_drop(...)` instead of
module-wide `drop_impls.is_empty()` so non-drop helpers in drop modules stay on
SSA, WASI SSA supporting `Type::Scalar(S::Void)` return, void
`Instruction::CallEffect` with `I::Drop` gated to prevent stack underflow, and
`Terminator::ReturnVoid` iff `return_type == Void`,
transitive `(drop_fn_idx, drop_fields_fn_idx)` helpers emitted after
trampolines covering `Named` struct/enum including 0-field `Drop` structs,
`Option`, `Result`, `Tuple`, `List` reverse 8B loop, and `Map` reverse 16B AoS
loop at value offset 8, LIFO `drop_scopes` + `loop_scope_depths` across
params/statements/`move`/`match`, and lazy `I::If` lowering for `select` with
drop/`move` arms). Fixed-layout owners without their own `Drop` support independently moving fields and dropping the remaining fields. Moving fields out of a type with its own `Drop` remains rejected. Updating a destructible field drops the old field after evaluating the replacement. Pure cycles with supported WASI collections and references use depth-checking wrappers. Standard WASI compilation does not grant network access. The explicit `axion wasm-net <file.ax> <function> <output.wasm>` target produces an experimental reactor importing one operation from `axion_net_v1`. It accepts a pure prefix followed by a terminal TCP connect, send, receive, UDP bind, send, receive, local address or close operation, without a postcondition. Strings and byte lists use host-owned handles and the return value is a host-owned result handle. The embedder must provide the matching imports and trap on protocol errors. Reference hosts and a loopback example are in `crates/axion-wasm/examples`. Hosts require an explicit numeric endpoint allowlist, with limits of 16 sockets, 64 calls, 128 value handles and 64 KiB per byte list. Socket operations time out after five seconds. UDP receive returns a result containing the peer address and byte list. Local address lookup returns the bound address without granting permission to use it as a destination. UDP bind, destinations and received peers require explicit allowlist entries. DNS and listeners are outside this ABI. The embedder must also limit guest execution. The
destination file must be new.

For project tooling, `axion-pkg` provides `init`, `tree`, `verify`,
`AXION_PKG_CACHE`, duplicate type/trait checks, and distinct diagnostic codes
(`E6002`/`E6003`/`E6004`). The language server `axion-lsp` indexes
`affine_struct`, `affine_enum`, and `ref` types (tracking user type arguments
in `list_new`, `map_new`, `cast`, `chan_new`, `none`, and >=3-arg
`ok`/`err`/`box_new`/`cell_new` in `symbols.rs`) and provides hover for local
params/`let`/`try_let` (displaying `Type::Ref`, `Type::Tuple`, `Type::DynTrait`,
etc.), hover effects, built-in `Drop` trait and `impl <Trait>` footers on
`Struct`/`Enum`, span-preserving top-level diagnostics (`e.function.is_empty()`)
with `{function}: {message}` prefixes for peer/imported errors,
`documentSymbol`, `workspace/symbol`, cross-file completion, and
`axion.json`/`.axion-deps/` workspace awareness.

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

## Host execution controls

The optional `AXION_CAPABILITIES` environment variable restricts host operations
by category. Supported names are `files_read`, `files_write`, `environment`,
`arguments`, `network`, `database`, `console`, `clock`, `process` and `ffi`. An empty
value denies all categories. Invalid lists deny access. An unset variable
preserves the trusted-program behavior. Process and FFI operations additionally
require their existing host opt-ins. `AXION_NETWORK_ALLOW` optionally restricts
resolved socket addresses to a comma-separated list of IPs or CIDRs.
`AXION_FUEL` bounds instrumented execution steps. The Linux CLI provides
`limit-run` for resource-limited child execution. These controls do not provide
filesystem isolation. See `docs/ENGINEERING_CONTROLS.md` for backend limits.


## Experimental programmatic tool calling

The interpreter supports `(tool_call "qualified.name" args...)` when a host
provides a matching catalog and binds a matching registry. Calls require
`io` and return `(result T json)`. Tool schemas support scalar and compound
values. Records are represented as tuples in lexicographic field order.
Authorization is host-owned and denied by default. The verifier models external
results as arbitrary values. Hybrid compilation and the WASM host ABI support
restricted subsets. See [PTC](PTC.md) for their limits.

The opt-in core targets `wasm-strings` and `wasm-lists` expose separate import-free ABIs for pure string and scalar-list functions. Their memory limits, supported operations and host requirements are documented in `docs/WASM_CORE_STRINGS.pt-BR.md` and `docs/WASM_CORE_LISTS.pt-BR.md`.


The opt-in `axion wasm-net-session` target supports stateful TCP/UDP calls, TCP listeners with explicit incoming IP permissions, host-provided DNS records, result matching, loops and supported contracts. It imports `axion_net_v2`. The session ABI and limits are documented in `docs/WASM_NETWORK_SESSIONS.pt-BR.md`. Core string and scalar-list targets also check supported preconditions and postconditions at runtime.
