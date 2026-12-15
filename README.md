# meta-meta-coil

**Write a Coil metaprogram against the facts it needs. Let the project decide
who supplies them.**

A live editor turns `run` into a forwarder. Safe Coil needs to check the
function containing the user's code. A call counter has the same problem.
Each transform can publish the two bindings when it creates them. Both can
then use the same project policy, ownership checker and diagnostics.

This repository is the `interop` Coil package. It has no dependencies outside
Coil. [Read the contract reference](docs/contracts.md) or
[follow one edit through the live platform](examples/live-safe/README.md).

## Try it

With a [recent Coil toolchain](docs/toolchain.md) including `coil.jit`, run the standalone
suite or just the [small example](examples/basics/src/main.coil).

```sh
./test.sh
(cd examples/basics && coil check src/main.coil)
```

To [try both libraries together](docs/toolchain.md#try-the-libraries-together),
clone [coil-live](https://github.com/jimmyhmiller/coil-live) and
[safe-coil](https://github.com/jimmyhmiller/safe-coil) next to `meta-meta-coil`.
Run these commands from `meta-meta-coil`.

```sh
./test.sh --integration
cd examples/live-safe
coil run src/inspect.coil -- live
coil run src/inspect.coil -- counter
```

The inspector prints each pass, its input providers, outputs, phase constraints
and state claims. It can generate a diagram without compiling the application.

![Compiler and Live data feed project review, then the program view, the function analysis and two independent checks.](docs/live-plan.svg)

Blue boxes supply facts from earlier compiler phases. Yellow boxes supply or
compute facts in the current plan. Green boxes check them. Thicker lines mark
providers the project pinned. Switch to the counter and the two checks keep
the same inputs.

## Write a pass

Add the package to your project's `Coil.toml`, adjusting the relative path for
your checkout.

```toml
[dependencies]
interop = { path = "../meta-meta-coil" }
```

In an ordinary Coil module, `define` gives each input a lexical binding. Here
`Input` is a single integer syntax object. The result has one row containing
one integer.

```coil
(module myapp.rules)
(import "interop.define" :use [define])
(import "interop.plan" :as plan)
(import "coil.primitive" :as p)
(import "coil.meta" :as meta)

(define increment
  (pass increment (reads (Input one Int)) (writes (Output one Int)))
  `((Output (~(+ 1 (p/code-int Input))))))

(define confirm
  (check confirm (reads (Answer one Int)) (at checked))
  (unless (= 42 (p/code-int Answer))
    (p/error "expected 42")))

(defn inspect [(modules Code)] (-> void)
  (let [seed (plan/given `seed `((Start one Int)) `((Start (40))))
        a (plan/instance `a (increment) `((Input Start) (Output Middle)))
        b (plan/instance `b (increment) `((Input Middle) (Output Answer)))]
    (plan/run modules `() `((Answer b)) [(confirm) b a seed])))

(meta/register-checker inspect)
```

Save this as `src/rules.coil` in package `myapp` and run `coil check
src/rules.coil`. The project uses the same pass twice. It registers the check
first, but the dependencies determine the order `seed → a → b → confirm`.
The pin `(Answer b)` makes the choice of provider explicit. The
[executable wiring tests](tests/src/wiring.coil) also cover optional values,
multi-column rows, keyed relations and broken connections.

## Where the information comes from

| When | What you can ask for |
| --- | --- |
| Planning | `plan/contract` returns a declaration as ordinary `Code`. `graph/describe` and `graph/connections` work on declarations alone. |
| During a hook | The project hands Coil's modules to the planner. Each callback receives only its declared relations. The planner validates every result before a consumer can read it. |
| Across hooks | A transform publishes named facts for the current submission. A later phase reads them using the same contract. Syntax objects keep their compiler identities. |
| Across edits | `interop.session` gives each participant named cells in Coil's existing transaction. Commit preserves staged cells. Rejection and abort keep the previous cells. |

Ordinary checking and self-contained rewrites work in a normal build.
**Cross-phase publications and persistent cells require a JIT session or
`coil build --emit-state`.** Regenerate saved state after switching to this
version. The compiler still controls expansion, type checking and whether a
candidate commits. Live controls code replacement.

## Choose the boundary

The project selects trusted implementations and grants. A schema can catch a
missing writer, a changed type, a conflicting state claim or a cycle. A
declaration cannot prove that native metaprogram code tells the truth or
prevent it from calling other compiler APIs. The live example checks a small
application interface and keeps the driver and policy outside the editable
set. The app and the platform host are both editable.

| Start here | For |
| --- | --- |
| [define](src/define.coil) · [plan](src/plan.coil) | Authoring, registering and running passes |
| [graph](src/graph.coil) · [explain](src/explain.coil) | Planning, diagnostics, text and Graphviz |
| [session](src/session.coil) · [transaction tests](tests/src/session.coil) | Phase handoff, multiple state owners and rollback |
| [publication](src/publication.coil) · [view](src/view.coil) · [functions](src/functions.coil) | Interposed functions, exact identities and checked dependencies |
| [project wiring](examples/live-safe/src/pipeline.coil) · [policy](examples/live-safe/src/policy.coil) | Putting Live, Safe and independent passes together |
