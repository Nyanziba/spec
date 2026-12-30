---
title: Default values of parameters
authors: [bea4dev]
status: accepted
issue:
touches: [intro.experimental, grammar.decl, fn.args, ext.decl, ext.export, fmt.signature, cmd.pome, lsp.completion, diag.list]
requires: []
related: [implementation-param-patterns, method-call]
pr: 102
decided: 2026-12-31
implementation: emela-lang/emela#1767
---

# Default values of parameters

## Summary

A parameter of a top-level fn can have a default value. A call that leaves the parameter out passes that value. It lands as the experimental feature `default-arguments`.

```emel
fn connect(host: String, port: Int = 5432, tls: Bool = False) -> String {
  "#{host}:#{port}#{if tls { " tls" } else { "" }}"
}

connect("a")               # a:5432
connect("b", 1)            # b:1
connect("c", tls: True)    # c:5432 tls
```

## Motivation

- A function with many settings of which a call gives few has three forms today: a call that writes all of them, a record of settings with a constant to update (`connect(Options(tls: True, ..DEFAULTS))`), or one function for each combination. The first grows with each setting, the second needs a type and a constant for each function, and the third does not scale past two.
- Adding a parameter to a public fn breaks every call. When the parameter is added after the others and has a default value, the calls that exist keep compiling. Added before another parameter, it takes the place of an argument passed by position: with `b: Int = 0` added before the `a` of `fn f(a: Int)`, `f(1)` passes 1 to `b`, and `a` is missing (E3101).
- The parts of a user interface show both. A button has a style, a variant, an icon and a state besides what it does, and most calls give one or two of them.
- A record of settings does not work where a setting is a function with effects of its own (`style: fn() -> List[Style] fails {} uses { R }`), since R is then a type parameter of the record, and the constant with the defaults has to choose one.

## Proposal

### Syntax

```ebnf
param = "self" | lower_name [ ":" type [ "=" expr ] ]
```

- The type is written, as for any parameter of a top-level fn (E3006).
- Any parameter can have a default value, in any position. One that comes before a parameter without a default value can be left out only when the later ones are named (`first(b: 2)` for `fn first(a: Int = 1, b: Int)`).

### Meaning

- A call that names the fn and does not pass a parameter that has a default value passes the value of the default expression. This holds for a direct call, for `x |> f(...)` and `x |> f`, and for a method call `x.f(...)`. A parameter is passed by position or by name as before, and the rules for that do not change.
- The default expression is evaluated at each such call, after the arguments that are written. When several are left out, they are evaluated in the order of the parameters.
- The default expression sees the names of the module of the fn and the type parameters of the fn, wherever the call is. It does not see the other parameters (E2101).
- A default value belongs to the name of the fn, not to its type. A function value has all the parameters: `f` in `List.map(xs, f)` has the type that it has without default values.
- `self` cannot have a default value.

### Typing rules

- The default expression is checked against the type of the parameter, for every instantiation of the type parameters of the fn. So `more: List[A] = []` is accepted, and `x: A = 1` is not (E3001).
- Its E and R are empty (E3201, E4301). A call therefore has the E and R that it has with the argument written, and the order of evaluation can be seen only through a defect or an evaluation that does not end.
- The bounds of the type parameters can be used, as in the body.

### Where it is not allowed

- Constructors, operations of effects, handler members, the init of a handler, `dyn handler`s and their members, layers, fns of traits and impls, local fns, loop expressions and anonymous functions: a compile error (E1215). An operation is called through a capability whose handler is not known at the call, and a local fn and an anonymous function are values. The others can be added later without a change of what this proposal defines.
- For constructors, it has to be decided first what a default value means for patterns, for a derived Decode, and for an update (`..DEFAULTS`). If it is needed, it is a proposal of its own.

### The host

- A parameter of an `@external` fn can have a default value, though the fn has no body. The call in Emela passes the value, and the host function receives every argument.
- The host passes every argument to an `@export` fn. A default value has no effect there, as for a function value, and it is not part of the exported declaration.

### Public API

"Comparing the public API" (`[cmd.pome]`) looks at whether a parameter has a default value, besides the types:

- Removing a default value is incompatible: it breaks the calls that leave the parameter out.
- Adding a default value to a parameter that exists is a compatible addition.
- Adding a parameter is incompatible, as today, also with a default value. Even where it breaks no call, it changes the type of the fn, so a use as a function value breaks.
- A different default value is a change of behavior, which is not compared.

### Language server

Signature help shows the default expression after the type of the parameter, as it is written (`port: Int = 5432`).

## Diagnostics

- [ ] E1215 (new): a default value on a parameter that cannot have one. The message is `a default value can be given only to a parameter of a top-level fn`.
- [ ] E3101: the number of arguments that a fn takes is written as a range when it has default values: ``wrong number of arguments: `connect` takes 1 to 3, found 0``. When the number is in the range and a parameter without a default value is not passed, as in `connect(tls: True)`, the message names it: ``missing argument `host` in call of `connect` ``.

- [ ] E1101: in a module that does not enable the feature, the `=` after the type of a parameter is E1101 at `=`, as today, with the note of the feature and ``= help: enable it with `default-arguments = true` in the `[experimental]` of `Pome.toml`, or with `--experimental-default-arguments` `` (`[intro.experimental]`).

## Compatibility

Adds a form. No program that compiles now changes.

`=` after the type of a parameter is a syntax error today.

## Implementation

- `emela-syntax`, `emela-resolve`: the default expression becomes a fn of its own without parameters and with the type parameters of the fn, whose `fails` and `uses` are empty. A call gets a call of it for each parameter that is left out.
- `emela-fmt` and signature help.
- `emela publish`: the comparison of the public API.
- It is implemented in `calyx-reloaded` of bea4dev/emela, without the experimental feature and the comparison of the public API. The fn that a method call `x.f(...)` calls is known once the type of x is, so the arguments of each fn named `f` that has default values are made when names are resolved, and those of the one called are taken.

## Alternatives

- **A record of settings.** Above. It needs no change of the language, and remains right for settings that are passed on or stored.
- **Overloading by the number of arguments.** The name of a fn would no longer say what it is as a value.
- **Default values that see the earlier parameters** (`end: Int = start + 1`). It makes the order of evaluation and of the parameters matter. `Option` and a match in the body cover it.
- **Default values with effects.** The E and R of a call would then depend on what it leaves out.
- **Only parameters at the end.** Named arguments make the restriction unnecessary.

## Prior art

Scala, Kotlin, Swift, Python and OCaml (optional arguments) have default values with named arguments. Gleam, Rust and Elm do not, and use a record or a builder.

## Open questions

## Decision

Adopted by Allianaab2m without the approval of the language's author or of two members of the Core team.
