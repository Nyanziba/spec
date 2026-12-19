---
title: Parentheses on the items of a with that open something
authors: [Alliana]
status: draft
issue: emela-lang/spec#18
touches: [module.resolution, grammar.decl, grammar.expr, effect.decl, effect.use, effect.with, effect.handler, effect.layer, effect.escape, effect.async, effect.state, effect.label, type.rules, task.group, task.combinators, task.deferred, task.queue, ext.decl, test, lib.layers, lib.http-service, api.std.console, api.std.process, api.std.http, api.std.platform, api.test-handlers, fmt.wrap, lsp.hover, lsp.code-action, diag.list]
requires: []
related: [handler-init-arguments, layer-parameters, with-parenthesized-items, handler-value-by-self]
---

# Parentheses on the items of a with that open something

## Summary

- An item that opens something always has parentheses, also without arguments: `with ConsoleLogger()`, `with AppBase()`, `with tasks = Task.Group()`, `L by FileLog()`, `with Files.Scratch()`.
- An item without parentheses refers to something that already exists: `with L`, `L by E`.
- A handler with fields and without init is opened with its fields as arguments (`handler Retry(times: Int): RetryPolicy` as `Retry(times: 3)`). E4006 is removed.
- The name of a built-in handler that is also the name of its effect (`Queue`, `Deferred`, `Semaphore`) means the handler when parentheses follow, and the effect otherwise.

## Motivation

### Opening and referring look the same

- `with H` opens a new handler, while `with L` refers to a provider that already exists. `L by H` opens, while `L by E` refers. Which one it is depends on what the name was declared as (spec#18).
- `with d = Deferred` opens a handler whose name is also that of an effect, and `[module.resolution]` needs a list of positions to say which of the two is meant.
- An item without arguments is written in three ways: `with H` and `with AppBase` cannot have parentheses (E4104), `with E.M` can, and `with c.M()` must.

### Adding a parameter changes how a handler is opened

`with H` becomes `with H(...)` when its init gets a parameter that has a value to pass, and a handler that only holds settings has to declare an init that passes each parameter to the field of the same name:

```emel
handler Retry(times: Int): RetryPolicy {
  init(times: Int) { Self(times:) }

  fn attempts() { self.times }
}
```

## Proposal

### Syntax

```emel
handler Retry(times: Int): RetryPolicy {
  fn attempts() { self.times }
}

with SystemClock(), Retry(times: 3) { ... }

layer AppBase {
  EnvConfig()
  ConsoleLogger()
}

with AppBase(), AuditLog by FileLog() { ... }
```

The grammar is not changed: a supply already has optional parentheses. Whether they are needed depends on what the name was declared as.

### Meaning

- An item, the right of `by` and an item of a layer that open a handler, a layer or a handler member have parentheses. Without parentheses, the name MUST be that of a label, or, on the right of `by`, of an effect or a label.
- This does not depend on how the handler is declared: `handler H: E` and `handler H(): E` are both opened as `H()`. The declaration of a layer is not changed (`layer AppBase { ... }`).
- A handler without init has an implicit one. Its parameters are the fields of the handler, with their names and types, in the order of their declaration, and it makes the value with `Self(...)`. Without fields it has no parameters. A handler that checks its arguments, or whose parameters are not its fields, declares an init, and then has no implicit one.
- An inner handler without init has the implicit init too. Like a declared one, it has to take the parameters of the handler member, with the same names and types (E4011).
- A name that is both a built-in handler and its effect names the handler when parentheses follow, and the effect otherwise.

### Typing rules

The types of the parameters of an implicit init are those of the fields. A function type without `fails` and `uses` in a field stays a function that does not fail and has no effects (`[type.fn]`). The arguments of an implicit init are checked as those of a declared one, and determine the type arguments of the handler in the same way (`[effect.with]`).

## Diagnostics

- [ ] W4101 (new, until 0.30) and E4108 (new, from 0.30): an item of a with or a layer, or the right of `by`, opens without parentheses. Help: ``write `ConsoleLogger()` ``, with a quick fix that adds `()`
- [ ] E4104: `H()` for a handler whose init takes no parameters, and `AppBase()` for a layer without parameters, are no longer reported. An argument given to them still is, and so are parentheses after a label or an effect
- [ ] E4104: a handler with fields and without init, written without arguments, is reported here
- [ ] E4006 (a handler with fields and without init): retired, with its quick fix
- [ ] E4011: also reported for the implicit init of an inner handler

## Compatibility

- The parentheses are accepted, and the forms without them are warned about (W4101), from the patch release that implements this proposal. From 0.30 they are errors (E4108). Nearly every program with a with is changed.
- No program changes its meaning. A label cannot stand for `Queue`, `Deferred` or `Semaphore` (E4201), so no program that compiles has one of these names on the right of `by`.
- What was E4006 becomes a program that compiles.

## Implementation

- The parser already reads `H()` as an item; the type checker stops rejecting it (E4104).
- The quick fix of W4101 and E4108 inserts `()` after the name and its type arguments.
- The implicit init is made before type checking, from the fields of the handler.
- The sources of std, the documentation and the tests are rewritten.

## Alternatives

- **Parentheses only with arguments, as now, and only the differences among handler members repaired.** Opening and referring still look the same.
- **Parentheses only for what acquires something.** Adding a resource to a handler would then change every place that opens it, and the place that opens it would show a detail of the handler.
- **A mark on a handler that forbids the implicit init.** Declaring an init already does it.

The constructors without fields of types, errors and enums (the second axis of spec#18) are not changed.

## Prior art

Not surveyed. The rule tells apart two uses of a name that only Emela's with has.

## Open questions

- How are whole projects migrated? The language server fixes one item at a time, and there is no command that applies fixes.

## Decision
