# One app, two ways to wrap it

The application computes a percentage and calls `Progress::report!`. The
host supplies this operation and also exports `trace!`. The project grants
only reporting. The same [application](src/app.coil) and
[checked pipeline](src/pipeline.coil) run with Live or a call counter.

## Run the demo

Follow the [setup instructions](../../docs/toolchain.md) to get a matching
Coil toolchain and put `meta-meta-coil`, `coil-live` and `safe-coil` next to
each other. Run these commands from `meta-meta-coil/examples/live-safe`.

```sh
mkdir -p ../../build
coil build src/main.coil -o ../../build/progress --emit-state ../../build/progress.state
../../build/progress ../../build/progress.state
```

The [driver](src/main.coil) keeps the original address of `app/run`. A call
through that pointer initially prints `75%`. The driver submits one change at
a time. Each expected refusal prints the diagnostic and checks the compiler
epoch. An unexpected outcome fails an assertion.

| Change | Result |
| --- | --- |
| The app changes `percent` to 80 | `80%` |
| The host changes `report!` | `Progress 80/100` |
| The app prints directly | Refused by the project |
| The app calls `trace!` | Refused even though the host exported it |
| The app drops a linear `Ticket` | Refused by Safe Coil |
| The app constructs `Progress` | Refused by Safe Coil's opaque type rule |
| The app changes the signature of `run` | Refused by this project's edit policy |
| An edit tries to change `live/only` | Refused by Live before the checks run |
| Call the original pointer again | `Progress 80/100` |
| The app redeems a ticket | `Progress 85/100` |
| The app changes `run` to add five | `Progress 90/100` |

[History](src/history.coil) owns a second durable cell. Its candidate
generation advances from the last **accepted** value. The repeated
`candidate generation 4` warnings show why rejected edits do not spend a
generation. Both the signature change and the attempt to change module
selection are rejected before the generation check runs.

To grant the diagnostic operation, add `(diagnostics demo.host.trace!)`
as a second row in `Grants` in [grants.coil](src/grants.coil) and rebuild.
The [integration suite](../../tests/integration.sh) tries the same call
before and after adding this row in a scratch copy. The second build
prints `trace 75` before the percentage.

Now build the same application with the [counter](src/meter.coil).

```sh
coil build src/counted.coil -o ../../build/counted --emit-state ../../build/counted.state
../../build/counted
```

It prints `75%` and `Meter counted 1 call`. The counter uses the saved-state
build for compile-time handoff. The executable does not load that state or
start a live editor.

## Follow one function

1. **Capture the bindings.** Live's BeforeExpand transform keeps `demo.app.run`
   as the public call target and gives the implementation a fresh identity.
   Both may print as `demo.app.run`. The transform publishes the actual syntax
   objects as it lowers the program. The counter records the same information
   while generating a different wrapper.
2. **Select a provider.** [Live composition](src/composition.coil) supplies
   `live.interop/pass`. The [counter entry](src/counted.coil) supplies
   `plan/source` with the counter contract. An ordinary unretained check of
   `src/main.coil` explicitly uses `publication/direct`. A missing publication
   during a retained submission is an error.
3. **Review the proposal.** [Project policy](src/policy.coil) selects app
   mappings, accepts specific infrastructure roles and scopes Safe Coil to
   the app and ticket modules that are present in this submission. The demo
   permits same-signature edits to `run`, `percent` and the host's `report!`.
4. **Build the view.** [The view pass](../../src/view.coil) resolves chains
   of public-to-body mappings. It removes approved helper definitions by
   module and exact local identity. It preserves the original forms and
   diagnostic locations. It refuses cycles, missing mappings, ambiguous
   omissions and attempts to hide a terminal implementation.
5. **Check it.** `safe.interop/with-opaque` receives `Surface`, `Scope` and
   `Opaque`. The [access check](src/access.coil) receives ordinary function
   bodies and their checked dependencies, the approved targets, the
   [grants](src/grants.coil) and the candidate generation. Neither check
   imports the other or needs to know which transform ran.
6. **Commit or discard.** Coil owns the transaction. A failed check leaves
   the previous Live dispatch and the history cell in place.

### The shared vocabulary

[interop.publication](../../src/publication.coil) defines the source ports.
A producer supplies all four, including empty ones.

| Relation | Rows |
| --- | --- |
| `Implementations` | Module, qualified public binding, qualified current body binding for each ordinary wrapped function |
| `Helpers` | Module, local generated binding, role such as `storage` or `forwarder` |
| `Publishers` | Module and local binding of a generated installation entry |
| `Changes` | Operation and subject. Live reports `replace-body` for a redefinition and preserves other operations as structured data. |

These are proposals. `review` produces the approved `Body` map and `Omit`
rows. `view` returns `Surface` and `Targets`. `functions` emits a row for each
ordinary top-level function in scope containing its binding, module, source
form and Coil dependency records. This also covers unwrapped helpers in
a partially transformed program.

Both provider names and the approved outputs are pinned by the
[project](src/pipeline.coil). To add a third provider, implement the
[publication contract](../../src/publication.coil), register the transform
at its compiler hook and pass its name and source to `pipeline/check`.
Keep the same roles and edit semantics, or change the review policy to
explain the differences.

## Inspect the plan

```sh
coil run src/inspect.coil -- live
coil run src/inspect.coil -- counter
coil run src/inspect.coil -- live dot > ../../build/plan.dot
dot -Tsvg ../../build/plan.dot -o ../../docs/live-plan.svg
```

The [inspector](src/inspect.coil) asks the project for the same pass list
and pins as the checker. It renders the plan at compile time. Only the last
command requires Graphviz.

## Limits

The example trusts its driver and the implementation of the selected
transform. `live/only` chooses which modules Live lowers. It does not
authenticate who submitted an edit. Here the driver controls both the app
and host submissions. The policy, grants and interface stay fixed.

The app rule covers ordinary functions, including their calls into other
checked app functions. It permits a short list of trusted base operations
and explicitly granted public host operations. It refuses primitive and
indirect calls in these bodies. The example does not establish confinement
of arbitrary Coil programs, macros, methods, global initialization or native
metaprograms. A platform that exposes more language constructs needs rules
for those constructs and for the code it trusts.
