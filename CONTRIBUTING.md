# Working on diamondback

| Folder | Holds |
|---|---|
| `rack.toml.wstemplate` | The can's name, toolchain, description and needs. Each commit writes `rack.toml` from it, with the commit's version: change this file, not `rack.toml` |
| `rack.toml` | The can's manifest. `rack lock` writes `MODULE.bazel` and `BUILD.bazel` from it |
| `src/`, `specs/`, `proofs/` | The can's source, what its functions may do, and their proofs. `src/table.rt` is generated |
| `conformance/` | The programs that run Test262's syntax cases, make `src/table.rt`, and measure the stack and the time |
| `limits/` | A crate that proves that it only allocates, and calls every public function of diamondback |
| `tools/` | `bazel.sh`, which builds those programs from this repository, and `mutants.sh` |

You need rack, the project tool of RattleRack, and its toolchain 0.27.376. Before a change is done:

```sh
rack lock && rack test        # every proof, and the tests
conformance/run.sh            # the table, and Test262's cases
(cd limits && ../tools/bazel.sh build //:limits)   # callers can prove their limits
tools/mutants.sh /tmp/mutants # breaks the code, and checks that the tests notice
```

The can holds the first three rows, `README.md`, `LICENSE` and `NOTICE`: `rack can list` shows what is in it.

If you change what a function does, change the mutant in `tools/mutants.sh` that breaks it. If you add a public function, call it
in `limits/src/lib.rt`: the can's own proofs pass even if its callers cannot prove what they do.

A change to a function that nests can change how much stack it takes. `conformance/bazel-bin/nesting/nesting KIB` runs every nesting on a thread
with that much, after `../tools/bazel.sh build //nesting` in `conformance/`. The README names the figures.
