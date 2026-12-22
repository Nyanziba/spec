---
title: Square root of Float
authors: [Nyanziba]
status: draft
issue: emela-lang/spec#42
touches: [intro.experimental, data.basic, api.float, target.number]
requires: []
related: []
---

# Square root of Float

## Summary

Add `Float.sqrt`, the correctly rounded square root. It gives the same bits on every target. The square root of a negative value is a NaN, not a defect. The name lands as the experimental feature `float-math`. A module that does not enable the feature does not find it.

## Motivation

A program that moves points between coordinate systems needs lengths. `Float` can subtract, multiply and add coordinates (`[api.float]`), but it has no square root, so the length of a vector cannot be written. Open question 44 asks whether the current functions of `Float` are enough.

`sqrt` is the last step of a length, of a distance, and of making a vector or a quaternion have length 1. The inverse sine and cosine, and the decompositions of a matrix, use it too.

Among the elementary functions, `sqrt` is the one that belongs in core.

- Every target has it as one operation, and IEEE 754 requires that operation to be correctly rounded. The targets therefore agree on every argument, as `[target]` requires.
- A library can only reach that operation through the compiler. An `@external` function is a boundary to the host of one target, and a library that uses one needs `[external] allow` in every program (`[module.pome]`).
- A library can compute a square root with the arithmetic of `Float`, but it takes several divisions, and a program that normalizes many vectors pays for them each time.

The other elementary functions can be written in Emela over the arithmetic of `Float`, with the same bits on every target. They can start in a library ("Later proposals"), and core stays small (`[lib.layers]`).

## Proposal

| Function | Signature | Result |
|---|---|---|
| `sqrt` | `sqrt(x: Float) -> Float` | The square root |

- `sqrt` is correctly rounded (roundTiesToEven). It MUST give the same bits on every target for the same argument, including the sign of a zero. The payload of a NaN is not fixed.
- `sqrt(-0.0)` is `-0.0`. `sqrt` of a negative finite value, and of `-Infinity`, is NaN. `sqrt(+Infinity)` is `+Infinity`. `sqrt` of a NaN is a NaN.
- `sqrt` is not a defect for any argument. A result outside the mathematical domain is a NaN, as division of `Float` already gives an infinity or a NaN (`[target.number]`).

### Experimental feature

The feature is `float-math`. In a module whose Pome does not enable it, `Float.sqrt` is not found (`[data.basic]`). Only the name is hidden.

```emel
fn distance(dx: Float, dy: Float, dz: Float) -> Float {
  Float.sqrt(dx * dx + dy * dy + dz * dz)
}
```

### Later proposals

The integer power, the trigonometric functions and `PI`, then `exp` and `log`, the power with a `Float` exponent, the other roots and the hyperbolic functions, are first written in a Pome. So are the traits that several numeric types share. Once their names, the bounds of their errors and the traits have been tried in programs that use them, a proposal can move them to a module of std, such as `Std.Math`. `Dynamic`, `Json` and `Shape` took that way.

`Float32`, a type for binary32, needs the compiler, so it is a separate proposal for core.

## Diagnostics

- [ ] No new code. A module that does not enable `float-math` gets E2102 (``module `Float` has no `sqrt` ``).

## Compatibility

- The change only adds a name. A program that compiles now still compiles, because a module that does not enable `float-math` does not find it.
- The feature is outside the compatibility guarantees (`[intro.experimental]`). It can land in a patch release (`docs/release.md` of emela-lang/emela).
- The result is fixed by the rounding, so a later implementation cannot change its bits.

## Implementation

- `sqrt` is a built-in function: `Math.sqrt` on JS, `f64.sqrt` on WASM, and `sqrt` of the C library on the native target.
- ECMAScript calls the result of `Math.sqrt` an implementation-approximated value. The engines of the supported hosts use the square root instruction of the processor, which is correctly rounded. The tests compare the bits of the targets with each other.
- Name resolution hides `sqrt` unless `float-math` is enabled.

## Alternatives

- Add the integer power, the trigonometric functions and `PI` to `Float` in the same proposal, as an earlier version of this one did. They do not need the compiler. Whether they belong in the module `Float`, which errors are acceptable, and how they reach `Float32` are easier to decide after they have been used, and a Pome can change them without a release of the compiler.
- Leave `sqrt` to a library as well. A correctly rounded version written in Emela took about 45 ns on the native target, and the built-in one about 4 ns (x86-64, the mean of 20 million calls in a loop). Every program that uses it would also depend on that library for a single operation of IEEE 754.
- Make a negative argument a defect. Division of `Float` already gives a NaN rather than a defect, and a NaN lets a later `is_nan` decide what to do. A defect would stop a pass over a point cloud at the first invalid coordinate.
- Add `hypot(x, y)`, the length of a vector of two coordinates that does not overflow when a square does. It does not give the length of a vector of three coordinates. A length belongs with the type of the vector, in a library.

## Prior art

- C (ISO/IEC 9899:2024, draft N3220): Annex F binds `sqrt` to the squareRoot operation of ISO/IEC 60559 (F.3), which is correctly rounded.
- WebAssembly: `f64.sqrt` is an instruction, and there is none for the trigonometric functions.
- Java: `Math.sqrt` is correctly rounded, while `Math.sin` may differ from the exact value by 1 ulp.

## Open questions

- Whether open question 44 is decided by this proposal together with `float-bits`, or remains open for the later proposals.

## Decision
