# Conformance

`run.sh` checks that `src/table.rt` is what `table/` makes of Unicode's files, and that diamondback answers Test262's syntax cases as they say.
It needs git, curl, a network for the first run, and an installed Rattle toolchain 0.33.440.

| Files | From | Pinned by |
|---|---|---|
| `UnicodeData.txt`, `DerivedCoreProperties.txt` | [Unicode Character Database](https://www.unicode.org/Public/17.0.0/ucd/), 17.0.0 | SHA-256, in `fetch.sh` |
| `test262/` | [Test262](https://github.com/tc39/test262) | Its commit, `2d7b22ad527737bf5017469aacffb5fa7ba19c60` |

They are too large to keep here: `fetch.sh` puts them in `.fetched/`. Test262 is under the BSD licence in `LICENSE-test262`.

## Which cases

Every `.js` file below `test/language` and `test/annexB/language`, but the `_FIXTURE` files, which are no tests of their own. Each is read in the
modes that its header names: as a module for the flag `module`; else as a script, and again with `"use strict";` before it, unless the flag
is `onlyStrict`, `noStrict` or `raw`.

| | Files | diamondback has to |
|---|---|---|
| The header says `negative` with `phase: parse` | 4,136 | refuse it |
| Any other | 19,815 | accept it, with a tree whose places nest and follow one another |
| Left out: a feature of a proposal that changes the syntax (`PROPOSALS` in `src/main.rt`) | 714 | |
| Left out: refused only for a regular expression's pattern. These are below `literals/regexp/`, and diamondback accepts them | 167 | |

`nesting/` nests each construct up to the limit on a thread with a given stack, and `speed/` takes the time of reading a file. None of this folder
is part of the can.
