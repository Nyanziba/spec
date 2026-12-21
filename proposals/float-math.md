---
title: Square root, hypotenuse and trigonometric functions of Float
authors: [Nyanziba]
status: draft
issue: emela-lang/spec#42
touches: [intro.experimental, data.basic, api.float, target.number]
requires: []
related: []
---

# Square root, hypotenuse and trigonometric functions of Float

## Summary

Add `Float.sqrt`, `Float.hypot`, `Float.sin`, `Float.cos`, `Float.tan`, `Float.asin`, `Float.acos`, `Float.atan`, `Float.atan2` and the constant `Float.PI`. A result outside the domain of a function is a NaN, not a defect. The names land as the experimental feature `float-math`. A module that does not enable the feature does not find them.

## Motivation

`Float` has conversion, rounding to `Int`, `compare`, `min`, `max`, `abs` and `is_nan` (`[api.float]`). It has no square root and no trigonometric function. Open question 44 asks whether the current functions of `Float` are enough.

- The Euclidean length of a vector, the distance between two points, and the normalisation of a direction all need a square root. Newton's method can approximate one, but the approximation, its stopping rule and its behaviour on subnormals and infinities would be rewritten by every program.
- A rotation, an angle from a direction, and the inverse of a rotation need sine, cosine and `atan2`.
- `[target]` requires the same program to give the same observable result on every target. `sqrt` of IEEE 754 is correctly rounded, so that requirement can be met. The trigonometric functions are not correctly rounded by IEEE 754, and the host libraries of the targets do not agree on every argument. The specification therefore has to say what "the same result" means for them.

## Proposal

### Functions

| Function | Signature | Result |
|---|---|---|
| `sqrt` | `sqrt(x: Float) -> Float` | The square root |
| `hypot` | `hypot(x: Float, y: Float) -> Float` | The square root of `x*x + y*y`, without overflow of the squares when the result is finite |
| `sin` / `cos` / `tan` | `(x: Float) -> Float` | The sine, cosine and tangent of `x` radians |
| `asin` / `acos` / `atan` | `(x: Float) -> Float` | The inverse sine, cosine and tangent, in radians |
| `atan2` | `atan2(y: Float, x: Float) -> Float` | The angle of the point `(x, y)`, in radians, in `(-PI, PI]` |
| `PI` | `const PI: Float` | The binary64 value nearest to π |

- Arguments are in radians. Conversion to and from degrees is multiplication by `PI / 180.0` and by `180.0 / PI`.
- A const name is an uppercase name (`[data.const]`), so the constant is `PI`.
- `sqrt` is correctly rounded (roundTiesToEven). `sqrt(-0.0)` is `-0.0`. `sqrt` of a negative finite value, and of `-Infinity`, is NaN. `sqrt(+Infinity)` is `+Infinity`. `sqrt` of a NaN is a NaN.
- `hypot(x, y)` is `+Infinity` if either argument is infinite, even if the other is NaN. Otherwise a NaN argument gives a NaN. `hypot(0.0, 0.0)` is `+0.0`.
- `sin`, `cos` and `tan` of `±0.0` keep the sign of the argument for `sin` and `tan`, and `cos(±0.0)` is `1.0`. An infinite argument gives a NaN. A NaN argument gives a NaN.
- `asin` and `acos` of an argument whose magnitude is greater than 1, and of an infinity, are NaN. `asin(±0.0)` is `±0.0`. `acos(1.0)` is `+0.0`.
- `atan(±0.0)` is `±0.0`. `atan(+Infinity)` is `PI/2`, and `atan(-Infinity)` is `-PI/2`.
- `atan2` follows the IEEE 754 `atan2` cases for signed zeros, infinities and NaNs. `atan2(+0.0, +0.0)` is `+0.0`, and `atan2(+0.0, -0.0)` is `PI`.
- None of these functions is a defect for any `Float` argument. A result outside the mathematical domain is a NaN, as division of `Float` already gives an infinity or a NaN (`[target.number]`).

### Same result on every target

- `sqrt` MUST give the correctly rounded binary64 result on every target.
- `hypot`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan` and `atan2` MUST give the same bits on every target for the same arguments, including the payload of a NaN result when the specification fixes that payload, and the sign of a zero. While the feature is experimental, they need not be correctly rounded. The implementation uses one algorithm, written so that every target evaluates the same IEEE 754 operations.

### Experimental feature

The feature is `float-math`. In a module whose Pome does not enable it, the names above are not found (`[data.basic]`). Only the names are hidden.

```emel
fn length(x: Float, y: Float, z: Float) -> Float {
  Float.sqrt(x * x + y * y + z * z)
}

fn yaw(x: Float, y: Float) -> Float {
  Float.atan2(y, x)
}
```

## Diagnostics

- [ ] No new code. A name that the feature hides is the existing "not found" diagnostic of `[module]`.

## Compatibility

- The change only adds names. A program that compiles now still compiles, because a module that does not enable `float-math` does not find the new names.
- The feature is outside the compatibility guarantees (`[intro.experimental]`). It can land in a patch release (`docs/release.md` of emela-lang/emela).

## Implementation

- `sqrt` is a built-in function: `Math.sqrt` on JS, `f64.sqrt` on WASM, and `sqrt` of the C library on the native target. Each of those is correctly rounded for binary64.
- The other functions are written in Emela, so that every target evaluates the same operations. `hypot` scales its arguments before squaring. The trigonometric functions reduce the argument and evaluate a polynomial.
- Name resolution hides the new names unless `float-math` is enabled.

## Alternatives

- Leave the functions to each host library. JS, the C library and a software implementation on WASM would then disagree on some arguments, and `[target]` would not hold.
- Make an argument outside the domain a defect. Division of `Float` already gives a NaN rather than a defect, and a NaN lets a later `is_nan` decide what to do. A defect would stop a pass over a point cloud at the first invalid coordinate.
- Add only `sqrt`, and leave trigonometry to a later proposal. Distance needs `sqrt`; a rotation and an angle need the trigonometric functions. They are one decision about the elementary functions of `Float`.
- Require correctly rounded trigonometric functions. No portable correctly rounded binary64 sine is fixed by IEEE 754, and requiring one would make the experimental feature wait on a much larger implementation.

## Prior art

- Correctly rounded square root, and elementary functions whose results are specified by cases for zeros, infinities and NaNs: IEEE 754.
- Arguments of trigonometric functions in radians, and a two-argument inverse tangent that takes the ordinate first: the usual mathematical convention, independent of any one library.

## Open questions

- Whether `exp`, `log`, `log2`, `log10` and `pow` belong in `float-math` or in a later feature.
- The greatest error, in units in the last place, that the trigonometric functions may have before `float-math` becomes stable.
- Whether `Float.PI` as a const is enough, or a later change should also give a function.
- Whether open question 44 is decided by this proposal together with `float-bits`, or remains open for further functions of `Float`.

## Decision
