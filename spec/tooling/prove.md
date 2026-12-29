# emela prove `[cmd.prove]`

Experimental (`contracts`). This appendix defines the command `emela prove`, which proves the contracts of a program (`[fn.contract]`) with Lean 4.

- `emela prove [path] [filter]` checks the program as `emela check` does. The path is determined by the same rules, and the command takes the same flags `--experimental-<name>` (`[cmd.build]`). When the check has an error, nothing is proved.
- For each contract in the source root it makes statements (below), and has Lean check a proof of each. Contracts of dependencies, core and std are not proved.
- With `--status`, the command does not start Lean. It writes the state of each statement (`[cmd.prove.result]`).
- When a filter is given, only the statements whose names contain it as a substring (case-sensitive) are proved.
- Lean is the command in the environment variable `EMELA_LEAN` if it is set and not empty, otherwise `lean` on PATH. A version of the compiler works with one version of Lean, which `emela prove --help` prints. When Lean is not found, cannot be started or has another version, it is E9101.
- `check`, `build`, `run`, `test` and the language server do not start Lean.

A contract of a fn `f` of the module `M` gives these statements.

| Statement | Says |
|---|---|
| `M.f.returns` | For all arguments for which the `requires` clause holds, the call returns a value |
| `M.f.ensures` | For the same arguments, the `ensures` clause without a name holds for the value that the call returns |
| `M.f.ensures.<name>` | The same, for the `ensures` clause with that name |

## Translation `[cmd.prove.translation]`

The command writes Lean definitions for the types and functions that the contracts reach.

| Emela | Lean |
|---|---|
| `Bool`, `()` | `Bool`, `Unit` |
| `Int`, `Int64` | `Int32`, `Int64` |
| `UInt8`, `UInt`, `UInt64` | `UInt8`, `UInt32`, `UInt64` |
| A tuple | A product |
| `List[A]`, `Option[A]` | `List A`, `Option A` |
| A `type` or an `enum` | An inductive type with the name of the type in its module, and constructors with the names in the program |
| A type parameter without a bound | A type parameter |

- The parameters and the return type of a fn with a contract have types of this table. For another type, and for a construct in a reached function that has no translation, the diagnostic is `not supported yet` (`[diag]`).
- The translation of a call is one of three: a value, a defect, or no end. A fn that does not end for some arguments has a translation, and its statement `returns` cannot be proved for them.
- An operation has the meaning that this specification gives it, not that of the Lean operation with the same symbol: integers wrap around, and division by zero is a defect (`[target.number]`).
- A function of core and std that has a body is translated as any other. For an `@intrinsic` one, the compiler has a definition in Lean. A function that reaches an `@external` one has no translation.

## Files `[cmd.prove.files]`

| Path in the project | Contents |
|---|---|
| `spec/` | Specification files: Lean files with the definitions that clauses use |
| `proof/` | Proof files: Lean files with theorems |
| `prove.lock` | Which statements are proved. The command writes it, and it is meant to be committed |
| `target/emela/prove/` | What else the command writes |

- The proof file of a module has the path of the module name: `proof/Http/Client.lean` for `Http.Client`. Other files in `proof/` can hold lemmas for several modules.
- A theorem of a proof file proves the statement that has its name in the namespace `Proof` (`Proof.Range.clamp.returns` for `Range.clamp.returns`). Its type is the statement (E6103).
- A theorem in the proof file of a module `M`, whose name is `Proof.M.<f>.returns`, `Proof.M.<f>.ensures` or `Proof.M.<f>.ensures.<name>` and for which there is no statement, is E6103.
- A specification file can import other specification files, the translated types, and the library that comes with Lean. Importing a proof file is E6105. An error that Lean reports in a specification file or a proof file is E6105 too.
- `prove.lock` has, for each statement that was proved, a digest of what the proof depends on: the translation of the functions that it reaches, the contract, the specification files, the version of Lean and, when the theorem is from a proof file, the proof files. The format is implementation-defined.
- In single-file mode there are no specification files, no proof files and no `prove.lock`.
- The specification files and proof files of dependencies are not read.
- `emela prove` runs the code in the Lean files of the project, because Lean runs code while it checks a file. The other commands do not read these files.

## Results `[cmd.prove.result]`

- A statement is proved when Lean accepts the theorem of the proof file for it, or, when there is none, a proof that the command finds by itself. Which proofs it finds is implementation-defined, and MAY change between versions.
- A theorem is accepted only when the kernel of Lean checks it, and everything it depends on, in a process that does not run code of the project.
- The statement and its proof depend on no axioms other than `propext`, `Classical.choice` and `Quot.sound`. Any other one, including the one that stands for an unfinished proof, is E6104.
- For each statement, in the order of the modules and of the source, the command writes a line to standard output: `proved` or `unproved`, and the name of the statement. The path of the proof file follows in parentheses when the theorem is from one. The last line, after a blank line, has the counts.
- Before it looks for a proof, the command MAY evaluate the translation for sample arguments. When a statement does not hold for one of them, it is not proved.
- For each statement that is not proved, E6102 is reported at the clause (for `returns`, at the name of the fn). Its notes have the goal that is left and, when one is known, arguments for which the statement does not hold.
- With `--status`, the word is `proved` when the digest in `prove.lock` is that of the current text, `stale` when it is another one, and `unproved` when there is none. No diagnostic is reported for these. A digest in the lock is not a proof: only `emela prove` checks one.
- The exit code is 0 when every statement is proved, and 1 otherwise. It is 0 when there is no statement.

Informative. A proof is about the Lean definitions that the command writes. It relies on the translation, on the definitions of the `@intrinsic` functions, and on the kernel of Lean. The stages of the compiler after the translation, the runtime and the host are not covered by it.
