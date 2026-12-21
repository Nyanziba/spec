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

Add `Float.sqrt`, `Float.hypot`, `Float.sin`, `Float.cos`, `Float.tan`, `Float.asin`, `Float.acos`, `Float.atan`, `Float.atan2` and the constant `PI` of `Float`. A result outside the domain of a function is a NaN, not a defect. The names land as the experimental feature `float-math`. A module that does not enable the feature does not find them.

## Motivation

A program that measures space needs a distance. The Euclidean distance between two points is the length of the difference of their coordinates. `Float` can subtract, multiply and add those coordinates (`[api.float]`). It can order finite values with `<`, and `compare` gives a total order that puts NaN last. It cannot take a square root, so the length of that difference cannot be finished. Open question 44 asks whether the current functions of `Float` are enough.

Distance is why a square root is required, and a square root alone is not enough to write a distance that stays finite whenever the mathematical distance is finite.

- `sqrt` is the last step of a length. The length of one coordinate is `abs`. The length of two or more coordinates is the square root of the sum of their squares. Newton's method can approximate a square root, but every program would then choose the approximation, the stopping rule, and the behaviour on subnormals and infinities.
- `hypot(x, y)` is the distance from the origin to the point `(x, y)`. It is also the distance between two points of a plane, when `x` and `y` are the differences of the coordinates. The expression `sqrt(x*x + y*y)` has the same mathematical value, and it is not a substitute: `x*x` overflows to infinity when `|x|` is large and the true distance is still finite, and it underflows to zero when `|x|` is small and the true distance is still nonzero. `hypot` divides by the larger absolute value before squaring, so a finite nonzero distance stays finite and nonzero. An infinite coordinate makes the distance infinite even when the other coordinate is NaN.
- A point of a cloud has three coordinates. Its distance from the origin is still a square root after the same scaling. This proposal adds `hypot` of two arguments, which is the distance on a plane and the step that scaling uses.

A length does not give a direction. A rotation, the angle of a displacement, and the angle between two directions need the trigonometric functions.

- `sin` and `cos` turn an angle into the two coordinates of a unit direction. Those two values are the entries of a rotation in the plane.
- `tan` is the slope of that direction, the sine divided by the cosine, where the cosine is not zero.
- `atan2(y, x)` is the angle of the point `(x, y)`. Both coordinates are arguments, so the four quadrants and the signed zeros stay distinct. `atan(y / x)` loses the sign of `x`, and the division is undefined when `x` is zero.
- `atan` is the angle of a slope when the quadrant is already known. It is the function to which `atan2` reduces when `x` is positive.
- `asin` recovers an angle from a sine, and `acos` recovers an angle from a cosine. The angle between two unit directions is `acos` of their dot product, after that product is kept inside `[-1, 1]`.
- `PI` is the half turn. The arguments of these functions are radians, and a half turn, a quarter turn, and the conversion to and from degrees are written with `PI`.

`Float` still has no exponential, logarithm or power. Those functions are not required to write a Euclidean distance or a rotation, and this proposal does not add them. Ordering is already present: `<` follows IEEE 754, and `Float.compare` is the total order used when a sort needs one (`[trait.builtin]`). Float does not satisfy Ord, because Ord returns Equal only when `==` is True and NaN is unequal to itself. This proposal does not change that.

`[target]` requires the same program to give the same observable result on every target. `sqrt` of IEEE 754 is correctly rounded, so that requirement can be met. The trigonometric functions are not correctly rounded by IEEE 754, and the host libraries of the targets do not agree on every argument. The specification therefore has to say what "the same result" means for them.

## Proposal

### Functions

| Function | Signature | Result |
|---|---|---|
| `sqrt` | `sqrt(x: Float) -> Float` | The square root |
| `hypot` | `hypot(x: Float, y: Float) -> Float` | The distance from the origin to `(x, y)`. The same value as the square root of `x*x + y*y` when that expression neither overflows nor underflows |
| `sin` / `cos` / `tan` | `(x: Float) -> Float` | The sine, cosine and tangent of `x` radians |
| `asin` / `acos` / `atan` | `(x: Float) -> Float` | The inverse sine, cosine and tangent, in radians |
| `atan2` | `atan2(y: Float, x: Float) -> Float` | The angle of the point `(x, y)`, in radians, in `(-PI, PI]` |
| `PI` | `const PI: Float` | The binary64 value nearest to π |

- Arguments are in radians. Conversion to and from degrees is multiplication by `PI / 180.0` and by `180.0 / PI`.
- A const name is an uppercase name (`[data.const]`), so the constant is `PI`. A qualified value ends in a lower name (`[grammar.expr]`), so `PI` is used through `import Float.{PI}`, not as `Float.PI`.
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
import Float.{PI}

fn distance(x1: Float, y1: Float, x2: Float, y2: Float) -> Float {
  Float.hypot(x2 - x1, y2 - y1)
}

fn yaw(x: Float, y: Float) -> Float {
  Float.atan2(y, x)
}

fn half_turn() -> Float {
  PI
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
- Add only `sqrt`, and leave `hypot` and trigonometry to a later proposal. A distance on a plane needs `hypot`, because the squares in `sqrt(x*x + y*y)` overflow and underflow. A rotation and an angle need the trigonometric functions. They are one decision about the elementary functions of `Float`.
- Add `exp`, `log` and `pow` in the same proposal. A Euclidean distance and a rotation do not use them.
- Require correctly rounded trigonometric functions. No portable correctly rounded binary64 sine is fixed by IEEE 754, and requiring one would make the experimental feature wait on a much larger implementation.

## Prior art

- Correctly rounded square root, and elementary functions whose results are specified by cases for zeros, infinities and NaNs: IEEE 754.
- Arguments of trigonometric functions in radians, and a two-argument inverse tangent that takes the ordinate first: the usual mathematical convention, independent of any one library.

## Open questions

- Whether `exp`, `log`, `log2`, `log10` and `pow` belong in a later feature. They are not part of this proposal.
- Whether `hypot` of three or more arguments belongs here, so that the distance of a point in space does not ask the caller to scale the coordinates.
- The greatest error, in units in the last place, that the trigonometric functions may have before `float-math` becomes stable.
- Whether the const `PI`, used through `import Float.{PI}`, is enough, or a later change should also give a function so that the value can be written qualified.
- Whether open question 44 is decided by this proposal together with `float-bits`, or remains open for further functions of `Float`, including the exponential functions.

## Decision
