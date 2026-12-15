# The contract language

A **declaration** is immutable Coil `Code`. An executable **pass** combines a
declaration with a callback, a constant or a publication from an earlier
phase. A **relation** is a named collection of rows passed between them.
The project registers passes at a normal Coil compiler hook.

| Question | Information required |
| --- | --- |
| Can ownership run with this provider? | Declarations and project pins |
| Which functions did this transform emit? | Its publication for this submission |
| Which function calls `percent`? | Coil's checked dependency facts |
| Which state survived the last edit? | The accepted compiler session |

## Declarations

```lisp
(pass inventory
  (reads (Program one Modules))
  (writes (Names many Module)))

(check ownership
  (reads (Surface one Modules) (Scope many Module))
  (at checked))

(source history
  (at after-expand)
  (writes (Generation one Int))
  (owns history.counter))
```

- A `pass` has `reads` and nonempty `writes`. A `check` only has `reads`.
  Use `(reads)` for no inputs.
- Either can add `(at PHASE ...)` to list the hooks where it is valid.
  Omission makes it phase independent. `(owns RESOURCE ...)` declares
  exclusive claims. The two optional clauses can appear in either order.
- A `source` names exactly one earlier phase and has nonempty `writes`.
  It may also declare `owns`. Reading its output never runs the transform
  again.
- Names are symbols. `compiler` is reserved. Pass names are unique in one
  plan. Each relation has one writer, even if it has many rows or no readers.
  To merge two sources, give their ports distinct names and write a pass
  that decides how to merge them.

### Schemas and rows

A schema is `(Name cardinality Sort ...)`. Each cell is a syntax object.
Consumers agree with the writer on the entire schema, including cardinality
and column order.

| Schema | Example result | Local variable in `define` |
| --- | --- | --- |
| `(Rate one Int)` | `(Rate (42))` | `Code` for `42` |
| `(Pair one Int Text)` | `(Pair (2 "ok"))` | `Code` for the row `(2 "ok")` |
| `(Limit maybe Int)` | `(Limit)` or `(Limit (5))` | `(Option Code)` holding the value when present |
| `(Scope many Module)` | `(Scope (app.main) (app.lib))` | `Code` list `(app.main app.lib)` |
| `(Log many Name Int)` | `(Log (a 1) (a 2))` | `Code` list of rows |
| `(Body map Binding Binding)` | `(Body (a b) (b c))` | `Code` list of rows with unique first columns |

`maybe` with several columns binds an optional row. `map` always binds rows.
`many` and `map` can have zero rows. An empty relation still has a writer and
a header. A missing writer always fails planning. Rows keep the order the
writer supplied.

| Sort | Check |
| --- | --- |
| `Name`, `Module` | Symbols with distinct schema roles. Compared by name as map keys. |
| `Binding` | A syntax identifier. Map keys are compared by `bound-identifier=?`. |
| `Int`, `Text` | Integer and string literals respectively. |
| `Modules` | A list of module records, each a nonempty list headed by a module symbol. |
| `Code` | Any syntax object, including the empty list. |

Only `Name`, `Module` and `Binding` can be map keys. These are shape checks.
Resolving a module, checking provenance or deciding which function may be
called is the job of a pass with the right compiler information.

### Inputs supplied by the runner

| Relation | Meaning |
| --- | --- |
| `(Program one Modules)` | The module records handed to this hook. An edit can contain only the modules being submitted. |
| `(Phase one Name)` | `before-expand`, `after-expand`, `checked-transform` or `checked`, as selected by the runner. |
| `(Mode one Name)` | `build` outside a session and on its first submission. `edit` on every subsequent submission, including a retry. |
| `(Options one Code)` | Explicit project data passed to the runner. |

## Authoring

Import `interop.define` with `:use [define]`. A definition expands into an
ordinary zero-argument constructor and a hygienic callback. Export the
constructor to make a reusable pass. Importing the definition alone does
not register a hook.

```coil
(define summarize
  (pass summarize
    (reads (Scope many Module))
    (writes (Size one Int)))
  `((Size (~(len Scope)))))
```

The body of a pass returns a list of named relations. A check reports
diagnostics with Coil's `p/report` or `p/error`. The macro appends an empty
result to a check. Input names are lexical bindings, so use names suitable
for Coil locals.

For a dynamic declaration or an existing implementation, use `plan/pass`.
Its second argument is `(p/fnptr-of callback)` for a function taking `Code`
and returning `Code`. The callback receives **only** its declared inputs, in
declaration order. `plan/rows` gets rows, `plan/single` gets one row,
`plan/value` gets a single cell, and `plan/column` flattens one-column rows.
`plan/unary` wraps a list of terms as one-column rows. All take facts and a
relation name except `unary`, which takes only the terms.

### Reusing and connecting passes

```coil
(plan/instance `count-app (summarize) `((Scope AppModules) (Size AppSize)))
```

Connections are `(local-name project-name)` pairs. The project sees
`AppModules` and `AppSize`. The implementation still sees `Scope` and `Size`.
Unlisted names pass through. Rewiring a source preserves the key and
declaration used to read the earlier publication. Rewiring never silently
duplicates a state owner.

Use `plan/given name schemas facts` to inject trusted constants.

```coil
(plan/given `project `((Scope many Module)) `((Scope (app.main))))
```

The pin `(Scope project)` tells the planner that the writer of `Scope`
must be the registered pass named `project`. The project chooses the actual
implementations. A pin verifies that the wiring matches that choice.

## Inspection and execution

| Operation | Result |
| --- | --- |
| `plan/contract pass`, `plan/declarations passes` | One public declaration or a list of them |
| `graph/describe pins declarations` | Validated declarations in execution order |
| `graph/connections pins declarations` | `(writer relation reader)` triples |
| `explain/text pins declarations`, `explain/dot pins declarations` | A human-readable plan or a Graphviz graph |
| `plan/describe pins passes`, `plan/connections pins passes` | The same inspection for executable registrations |
| `plan/evaluate modules options pins passes` | All facts including the runner's inputs |
| `plan/run modules options pins passes` | Runs the checked plan and returns the compiler checker result |

For repeated queries, `graph/prepare` returns an indexed graph. Pass a
reference to `graph/ordered` and `graph/links` to reuse the same analysis.
Keep the graph inside the current metaprogram invocation. Its scratch
storage belongs to the expansion allocator.

Planning validates clauses, phase restrictions, unique writers and claims,
pins, missing inputs and incompatible schemas. The scheduler processes edges
once and takes the alphabetically first ready pass. A cycle diagnostic
identifies the passes and relations in the cycle. A blocked downstream check
does not become part of that explanation.

Before callbacks run, execution validates every constant and earlier-phase
packet. A callback runs once per plan invocation. The runner checks that
each result supplies exactly the declared outputs before making them
available to consumers. There is no implicit union, retry or fixed point
inside a plan.

## Compiler phases

The project still registers Coil's hooks. The runner describes the phase and
checks the wiring. Coil determines when and how often a hook runs.

| Hook in Coil | Phase in a declaration | Example |
| --- | --- | --- |
| `meta/register-transform` with `phase/BeforeExpand` | `before-expand` | [Wrapping an application function](../examples/live-safe/src/meter.coil) |
| `meta/register-transform` with `phase/AfterExpand` | `after-expand` | [Counting accepted generations](../examples/live-safe/src/history.coil) |
| `meta/register-transform-once` on checked forms | `checked-transform` | [Consuming an earlier publication](../tests/src/session.coil) |
| `meta/register-checker` on checked forms | `checked` | [Project composition](../examples/live-safe/src/composition.coil) |

`plan/rewrite modules options pins passes forms boundary` evaluates a plan
and returns the module records in the named `(Forms one Modules)` relation
as Coil's `(do ...)`. The name is configurable. The boundary is one of two
forms.

- `(at after-expand)` selects the phase without sending any data onward.
  The rewritten forms go back to Coil. All intermediate facts stay local.
- `(source counter (at before-expand) (writes ...))` also publishes the
  listed outputs. They must match actual output schemas. A transform's
  declared state claims must travel in the source contract. An earlier
  source cannot own the same cell.

`plan/describe-rewrite pins passes forms boundary` checks those requirements
without executing the rewrite. `graph/describe-rewrite` takes declarations
instead of passes. A source must come from a strictly earlier phase. Compose
same-phase steps inside one plan with distinct intermediate relation names.

An existing transform can call `plan/publish! contract facts` directly.
A consumer registers `(plan/source contract)`. Both halves use the same
declaration. The packet contains that declaration and the output data, so
even an empty result cannot hide a changed schema. A source may publish
only once per submission. A BeforeExpand hook that revisits its own rewritten
forms can check `session/published?` to avoid reapplying the rewrite.

## Transactional state

Coil provides a single staged `Code` value per compiler session.
`interop.session` holds a versioned record containing the submission number,
named durable cells and this submission's publication packets. State owners
must all use the same protocol. Rebuild older saved states.

| Call | Observation |
| --- | --- |
| `active?`, `submission` | Whether a retained session exists and its submission number |
| `accepted key fallback` | The last committed value, even after a new write |
| `current key fallback` | The staged value when present. A forgotten cell returns the fallback. |
| `stage! key value`, `forget! key` | Replace or remove just this cell in the candidate |
| `rejected key fallback` | The compiler's rejected candidate when available |
| `published? key`, `published key` | Only a publication from the current submission. Reading an absent one fails. |

Each candidate inherits durable cells and starts with no publications.
A commit retains staged cells. A rejection or explicit abort leaves accepted
state untouched. Publication packets never supply a later edit's inputs.
Only `Code` belongs here. Do not retain native pointers, expansion-allocator
storage or opaque handles beyond the invocation that made them.

`owns` catches conflicts among declarations in the same graph. It neither
allocates a cell nor intercepts arbitrary native code. Name cells with a
project or package prefix and include each owner in the project plan. The
[session fixture](../tests/src/session.coil) exercises two owners, changed
schemas, missing and repeated publications, a legacy writer replacing the
whole session value, rollback, explicit abort and removal.

## Trust and compiler limits

The project must trust the registered code, authorize submissions and select
the modules to check. This library does not sandbox metaprograms. Validation
of shape and identity cannot prove that a wrapper preserves semantics.

On Coil `fc7948a3e0ac`, cross-phase state requires a JIT submission or a build
with `--emit-state`. In a retained build an AfterExpand rewrite of an imported
module can leave stale dependency answers. The example creates wrappers in
BeforeExpand. Ordinary unmarked callees in a forward query can also inherit
the caller's syntax context. `functions/uses-public?` queries in the reverse
direction for a public name and compares the actual caller by binding. It
does not erase the identity of the implementation being checked.
