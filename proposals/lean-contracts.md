---
title: Contracts of functions, written and proved in Lean
authors: [Nyanziba]
status: draft
issue:
touches: [intro.layers, intro.experimental, lex.continuation, kw.contextual, fn.contract (new), grammar.decl, fmt.signature, cmd, cmd.prove (new), cmd.prove.translation (new), cmd.prove.files (new), cmd.prove.result (new), diag.bands, diag.list, glossary.terms]
requires: []
related: []
---

# Contracts of functions, written and proved in Lean

## Summary

A top-level fn can have a contract: a `requires` clause and `ensures` clauses, whose contents are propositions of Lean 4. A new command `emela prove` translates the fn to Lean, makes one statement for each promise of the contract, and has Lean check a proof of each. It lands as the experimental feature `contracts`, for functions without errors and effects.

```emel
fn midpoint(low: Int, high: Int) -> Int
  requires { 0 ≤ low ∧ low < high }
  ensures { low ≤ result ∧ result < high } {
  low + (high - low) / 2
}
```

## Motivation

A type says what kind of value a function returns, and a test says what it returns for the arguments that somebody chose. Neither says what holds for all arguments.

```emel
fn midpoint(low: Int, high: Int) -> Int {
  (low + high) / 2
}
```

This function is correct for every small argument. `midpoint(1073742027, 1073742028)` is `-1073741620`, because the sum wraps around (`[target.number]`). A property test finds this only if its generator gives large numbers in pairs. A proof that the result is between `low` and `high` does not go through, and the values above are a counterexample that a decision procedure for bit vectors finds.

Emela is close to what a proof assistant works with:

- All values are immutable (`[dyn.memory]`), so a function without errors and effects is a function of its arguments.
- Errors and effects are in the type (`[type.judgment]`), so the compiler knows which functions these are.
- The result does not depend on the target (`[target]`), so one proof is about all of them.

### What the current specification allows

- `assert` in the body. It is checked at run time, for the arguments of that call, and a failure is a defect.
- Property tests with the Pome brix (`[test.attr]`). They check a sample of the arguments.
- A model of the function written by hand in a proof assistant. Nothing keeps it the same as the function when the function changes.

The last point is what this proposal is about: the program and what is proved about it belong together, one to one.

## Proposal

### Syntax

```ebnf
fn_decl      = [ "pure" ] [ "suspend" ] "fn" lower_name [ type_params ]
               "(" [ params ] ")" [ signature ] [ contract ] [ block ]
contract     = [ "requires" lean_clause ] { "ensures" [ lower_name ] lean_clause }   (* experimental contracts *)
lean_clause  = "{" lean_text "}"
```

- `requires` and `ensures` are contextual keywords. They are ordinary identifiers everywhere else.
- `lean_text` is not Emela. It extends to the `}` that closes the clause. Braces inside it are counted, except those in a comment, a string literal, a character literal or a name in `«»` of Lean.
- A fn with several `ensures` clauses gives each a name, except at most one.

```emel
fn clamp(x: Int, low: Int, high: Int) -> Int
  requires { low ≤ high }
  ensures in_range { Spec.Between low result high }
  ensures unchanged { Spec.Between low x high → result = x } {
  if x < low {
    low
  } else if x > high {
    high
  } else {
    x
  }
}
```

### Meaning

For all arguments for which the `requires` clause holds:

- the call returns a value: it ends, and it is not a defect
- each `ensures` clause holds for the arguments and that value, which the clause names `result`

A contract does not change the program. It is not evaluated, a call is not checked against it, and its presence changes neither the type of the fn nor the output of a build. Running out of memory or stack is outside it (`[dyn.memory]`).

Integers in a clause have the width that they have in the program, so `low + high` in a clause wraps around too. `low.toInt + high.toInt` is the sum without a limit.

### One promise, one theorem

`emela prove` translates the program to Lean definitions, and each contract to statements with fixed names:

| Written | Statement |
|---|---|
| a contract on `clamp` of the module `Range` | `Range.clamp.returns` |
| `ensures { .. }` | `Range.clamp.ensures` |
| `ensures in_range { .. }` | `Range.clamp.ensures.in_range` |

Each statement has exactly one theorem. A proof tactic of the compiler looks for it first. When the tactic does not find it, the author writes it in the proof file of the module:

| Path | Contents | Written by |
|---|---|---|
| `src/range.emel` | the program and its contracts | the author |
| `spec/*.lean` | the definitions that contracts use | the author |
| `proof/Range.lean` | the theorems that the tactic does not find | the author |
| `prove.lock` | which statements are proved, and of which text | `emela prove` |
| `target/emela/prove/` | the definitions and statements | `emela prove` |

- The author does not write the statement. The type of the theorem is the statement that the command makes, so a change of the function or of its contract changes what has to be proved.
- A theorem for a fn or a clause that no longer exists is an error (E6103), not a leftover.
- A specification file does not import a proof file, and a proof adds no axioms. To know what is promised, it is enough to read the contracts and `spec/`.

```lean
-- spec/Between.lean
def Spec.Between (low x high : Int32) : Prop := low ≤ x ∧ x ≤ high
```

### A specification function

A function can also be compared with a definition in `spec/`. No other clause is needed for this: `ensures { result = Spec.total items }` says that the two give the same value for all arguments.

### Typing rules

- A contract can be written on a top-level fn that has a body, a written return type, and an empty E and R, and that is not a test function (E6002).
- The parameters and the return type have the types for which `[cmd.prove.translation]` has a row.
- A clause is one Lean term of type `Prop` (E6101). `emela check` does not know Lean: it finds the end of the clause, and `emela prove` reports the rest.

### Command

`emela prove [path] [filter]` checks the program, writes the Lean files, runs Lean, and reports each statement as `proved` or `unproved`. The exit code is 0 only when all are proved. `check`, `build`, `run` and `test` do not start Lean and need no Lean to be installed.

```text
proved   Range.clamp.returns
proved   Range.clamp.ensures.in_range
proved   Range.clamp.ensures.unchanged (proof/Range.lean)
unproved Range.midpoint.ensures

3 proved, 1 unproved
```

Before Lean looks for proofs, the command evaluates the definitions for sample arguments. A statement that does not hold for one of them is `unproved`, and the arguments are in the diagnostic. A contract is often wrong when it is new, and an example says more than a failed proof.

`emela prove --status` compares `prove.lock` with the source and needs no Lean. A statement whose function, contract or proof changed since it was proved is `stale`. So a build machine without Lean can tell that a proof has to be done again.

### What a proof does not cover

The proof is about the Lean definitions. That these mean what the program means, that the later stages of the compiler and the runtime keep that meaning, and the Lean kernel itself, are trusted. The section `[cmd.prove.result]` says so, so that `proved` is not read as more than it is.

## Diagnostics

A new band E6xxx, with E60xx for contracts (reported by every command that checks) and E61xx for proofs (reported by `emela prove`).

- E6001 (new): the text of a clause is not closed, or has a string literal of Lean that a clause cannot have
- E6002 (new): a contract on a fn that cannot have one
- E6003 (new): a parameter named `result` in a fn with an `ensures` clause
- E6004 (new): two `ensures` clauses of a fn with the same name or without a name, or a second `requires` clause
- E6101 (new): a clause is not a Lean term of type `Prop`
- E6102 (new): a statement is not proved
- E6103 (new): a theorem in a proof file belongs to no statement, or has another type
- E6104 (new): a statement or its proof depends on an axiom that is not allowed
- E6105 (new): Lean reports an error in a specification file or a proof file, or a specification file imports a proof file

E9101 is also reported when Lean is not found.

## Compatibility

No program that compiles now changes. Without the feature, `requires` and `ensures` have no meaning. With it, they are contextual keywords, and a line that starts with one of them and `{` could not start a statement before. The feature can land in a patch release (`docs/release.md` of emela-lang/emela).

## Implementation

- `emela-syntax` (the clauses, the lexer mode for `lean_text`), `emela-fmt`, `emela-types` (E6002 to E6004), a new crate for the translation, `emela-driver` and `emela-cli` (the command).
- The translation starts from the Core IR before optimization. There, derives are expanded, and self tail calls are loops.
- A prototype works on one source file, with functions of `Int`, `Bool`, tuples and lists made of `if`, `match`, bindings, operators, calls and recursion. It is a separate program that uses the crates of the compiler and changes none of them: it takes the contracts out of the text before the compiler reads it.
- With Lean 4.37.1 it proves both functions of this proposal without a written proof, and also `endpoint` and `valid_range` of emela-ai, where `endpoint` is `min (start + size) length` without wrapping around. The axioms are `propext`, `Classical.choice` and `Quot.sound` only.
- emela-ai has theorems about a model of `endpoint` that was written by hand. They also prove the contract of the translated function, through a lemma that the two are equal for all arguments.
- For `(low + high) / 2` it reports `low = 6`, `high = 2147483646`, where the result is `-1073741822`.
- It compares the translation with the program on js, native and wasm. This check is needed: with `<` translated as `≤` on purpose, all five statements about `midpoint` and `clamp` were still proved, and only this comparison found the mistake. The tests of the implementation have to do the same for every row of `[cmd.prove.translation]`.
- A call is a value of a type with three cases (a value, a defect, no end), so a recursive function needs no proof that it ends to be defined. For each one the prototype also writes the theorem that an invariant holds for the result when every turn keeps it. Recursion on a list is proved without help, by induction on the list. A loop that counts an `Int` needs a written proof that it ends.
- Functions of core such as `List.reverse` and `List.take` are translated from their Emela bodies, and then proved to be the functions of Lean of the same names. Proofs about a caller do not have to look at their loops.
- A statement that is proved can be used in the proofs about the callers, in the automatic ones and in the proof files. For `chunk_ranges` of emela-ai (with `requires` in place of its errors), the two statements about its loop have written proofs. The other three, that it returns a value, that its ranges cover the length once and in order, and that none is longer than `size`, are proved without help from the contract of the loop.

It can be split into three pull requests: the syntax, the translation with `emela prove`, and proof files.

## Alternatives

- **Clauses in Emela expressions.** They need no second language, and can be run in tests. A Bool cannot say "for all", so a quantifier, implication and mathematical integers would have to be added for clauses only, and defined in Lean anyway. A reader who does not know Lean pays for the choice made here.
- **An SMT solver without a proof assistant.** More is found without help, but when the solver gives up there is no place to write the proof, and the solver is trusted.
- **Proofs inside the `.emel` file.** The proof is long and is not read to use the function. A change of a proof would be a change of the module.
- **A contract that only says what holds if the call returns**, with a separate mark for "returns a value". A function that never ends would then meet every contract, which a reader does not expect.
- **Failing the build when a statement is not proved.** Every build would need Lean, and a contract could not be written before its proof.
- **Checking clauses at run time when they are not proved.** A proposition with "for all" cannot be run, and the same program would behave differently depending on what was proved.
- **A separate tool outside the compiler.** This is possible, and the prototype is one: the crates of the compiler give it the desugared program. But the clauses are not Emela to the formatter, the language server and the compiler, so every file with a contract would have to go through the tool first.
- **Writing the function in Lean and generating Emela from it.** This is what leanfran-emela does, and there is no translation of Emela to trust. The function is then maintained in Lean, and calls the runtime of the generator. The two fit together: a definition in `spec/` that is generated to Emela can be the oracle of a property test, for functions that this proposal does not cover yet.

## Prior art

- Contracts whose proof obligations come from the compiler's intermediate representation, with the code, the vocabulary of contracts and the proofs in separate folders: Rattle, with its proof assistant AnTT. The separation of `spec/` and `proof/`, and the rule that reading a proof is never needed, come from there. Rattle also proves its backends down to the executable, which this proposal does not.
- Translation of a program to pure functions of a proof assistant, with proofs beside the output: Aeneas (Rust to Lean and others). Its result type has the same three cases.
- Contracts in the source and logic in a companion file, discharged by SMT solvers: MoonBit. Its integers are unbounded in proofs, so overflow is not seen.
- Laws beside a function, exported to Lean: Aver.
- `requires`, `ensures` and `refines` on functions of 16 languages, translated to Lean, with random tests before the proof and a lock file that tells which proofs are stale: leanfran. The lock and the search for a counterexample come from there. It has no backend for Emela.
- For Emela: leanfran-emela (Lean to Emela, used as a test oracle), and emela-ai and emela-web, which prove theorems about models of their functions and compare the models with the program on js, native and wasm. The comparison of the prototype comes from the last two. The models of emela-ai are partly written by hand, which this proposal replaces.
- Contracts that become checks at run time when the solver does not decide them: Vera.
- Specification and proof code in the language of the program: Verus, Dafny.

## Open questions

- The experimental statement `ensure` (`[fn.ensure]`) and the clause `ensures` differ by one letter and mean different things. Is another word better, such as `gives`?
- Should a contract always promise that the call returns a value, or should that be a separate mark?
- Should a caller that has a contract have to prove the `requires` clause of each fn it calls? Without it the proofs are still sound, because the caller is proved from the definition of the callee, but a call outside the contract is not reported.
- The proofs about a caller can use the contract of a function that it calls. Should they see its body too? The prototype tries with the body first. With the contract alone, a change of the body could not break a proof about a caller, but more has to be written in contracts.
- Which types and functions come next: String, Array with its limit on the size, Float, function types, and type parameters with a bound (whose impl can break the laws of the trait)?
- May a clause call Emela functions? A call can be a defect or not end, so its value in a proposition is not only its result.
- Should proofs that rely on compiled code be allowed? `bv_decide` proves more about fixed-width integers, but adds an axiom for each use. This proposal does not allow it.
- How are `fails` and handlers translated? Is the Lean model of effects and handlers (emela-lang/spec#128) the definition that the translation should be checked against?
- One version of the compiler works with one version of Lean, so an update of Emela can break proofs. Is that acceptable for a feature that is not experimental?
