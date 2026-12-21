---
title: IEEE bit patterns of Float, and binary32 and binary64 in Bytes
authors: [Nyanziba]
status: draft
issue: emela-lang/spec#43
touches: [intro.experimental, data.basic, lib.api-rules, api.float, api.std.bytes, target.number]
requires: []
related: []
---

# IEEE bit patterns of Float, and binary32 and binary64 in Bytes

## Summary

Add `Float.to_bits`, `Float.from_bits`, `Float.to_f32_bits` and `Float.from_f32_bits`, and add functions of `Std.Bytes` that read and write IEEE 754 binary32 and binary64 values in little-endian and big-endian order. The names land as the experimental feature `float-bits`. A module that does not enable the feature does not find them.

## Motivation

`Float` is IEEE 754 binary64 (`[target.number]`), but a program cannot observe the bits of a value, and cannot build a value from bits. Packed binary data therefore cannot be read as floating-point numbers.

- A point-cloud record stores coordinates as little-endian binary32. `Bytes.get` returns each byte as an `Int` from 0 to 255 (`[api.std.bytes]`), and `Float` has no conversion from those bits (`[api.float]`).
- Integer bit patterns already have `from_*_bits` and `to_*_bits` (`[lib.api-rules]`). `Float` has no corresponding pair, so a hash of a floating-point value, a quieting of a NaN payload, or a check of a signed zero has to go through `to_string` and `parse`, which do not keep the payload of a NaN or the sign of a zero.
- Issue emela-lang/emela#1101 asks for conversion between `Int64` and `Float` as numbers. That conversion is a different operation: `Float.from_int` already converts an `Int`, and a numeric conversion of `Int64` would round. This proposal reinterprets bits and does not convert numeric values.

A workaround that rebuilds a binary32 value from its sign, exponent and fraction in `Float` arithmetic can be written today, but it has to handle subnormals, infinities and NaN payloads by hand, and every reader of packed data would repeat it.

## Proposal

### Bit patterns of binary64

| Function | Signature | Result |
|---|---|---|
| `Float.to_bits` | `to_bits(x: Float) -> Int64` | The 64 bits of `x`, read as a two's complement `Int64` |
| `Float.from_bits` | `from_bits(bits: Int64) -> Float` | The binary64 value whose bits are `bits` |

- The two functions are inverses: `Float.from_bits(Float.to_bits(x))` is `x` for every `Float`, including NaN payloads and the sign of zero. `Float.to_bits(Float.from_bits(bits))` is `bits` for every `Int64`.
- The sign bit is the highest bit. `Float.to_bits(-0.0)` is the minimum `Int64`, and `Float.to_bits(0.0)` is 0.
- A NaN keeps its payload. Two NaNs that `==` treats as unequal can have different bits.

### Bit patterns of binary32

| Function | Signature | Result |
|---|---|---|
| `Float.from_f32_bits` | `from_f32_bits(bits: Int) -> Float` | The binary32 value whose bits are the 32 bits of `bits`, converted to binary64 |
| `Float.to_f32_bits` | `to_f32_bits(x: Float) -> Int` | The bits of `x` converted to binary32, as a two's complement `Int` |

- Every binary32 value is a binary64 value, so `from_f32_bits` is exact. The conversion of a NaN keeps the payload bits that binary32 holds, placed in the high bits of the binary64 fraction, and sets the quiet bit when the binary32 NaN is signaling. The conversion of a signaling NaN is a quiet NaN.
- `to_f32_bits` converts with roundTiesToEven, the default rounding of IEEE 754. A finite value whose magnitude is above the largest finite binary32 becomes an infinity of the same sign. A NaN becomes a quiet binary32 NaN whose payload is the high bits of the binary64 payload.
- `Float.from_f32_bits(Float.to_f32_bits(x))` is `x` when `x` is a binary32 value, including infinities and signed zeros. It need not be `x` when `x` is a binary64 value that binary32 cannot represent.

The 32-bit pattern is an `Int`, whose bits are the pattern in two's complement, because `UInt` is itself experimental (`unsigned-int`). A later change can add a `UInt` form.

### Bytes

`Std.Bytes` gains functions that read and write these values at a byte offset. The offset is 0-based. A read returns `None` when the offset is negative or fewer than 4 bytes (binary32) or 8 bytes (binary64) remain. A write returns `None` in the same cases, and otherwise the bytes with those positions replaced.

| Function | Signature |
|---|---|
| `get_f32_le` / `get_f32_be` | `(b: Bytes, offset: Int) -> Option[Float]` |
| `get_f64_le` / `get_f64_be` | `(b: Bytes, offset: Int) -> Option[Float]` |
| `set_f32_le` / `set_f32_be` | `(b: Bytes, offset: Int, x: Float) -> Option[Bytes]` |
| `set_f64_le` / `set_f64_be` | `(b: Bytes, offset: Int, x: Float) -> Option[Bytes]` |

- A read of binary32 is `Float.from_f32_bits` of the four bytes assembled in the named order. A read of binary64 is `Float.from_bits` of the eight bytes.
- A write of binary32 stores `Float.to_f32_bits(x)`. A write of binary64 stores `Float.to_bits(x)`.
- Little-endian puts the least significant byte at `offset`. Big-endian puts the most significant byte at `offset`.

```emel
import Std.Bytes

fn x_of(record: Bytes) -> Option[Float] {
  Bytes.get_f32_le(record, 0)
}
```

### Experimental feature

The feature is `float-bits`. In a module whose Pome does not enable it, the names above are not found (`[data.basic]`). Only the names are hidden.

## Diagnostics

- [ ] No new code. A name that the feature hides is the existing "not found" diagnostic of `[module]`.

## Compatibility

- The change only adds names. A program that compiles now still compiles, because a module that does not enable `float-bits` does not find the new names.
- The feature is outside the compatibility guarantees (`[intro.experimental]`). It can land in a patch release (`docs/release.md` of emela-lang/emela).

## Implementation

- `Float.to_bits`, `Float.from_bits`, `Float.to_f32_bits` and `Float.from_f32_bits` are built-in functions. JS reinterprets bits with a typed array, WASM with `i64.reinterpret_f64` and `f64.reinterpret_i64` and a conversion between binary32 and binary64, and C with a copy between `double` and `int64_t` and a conversion through `float`.
- The functions of `Std.Bytes` are written in Emela over `Bytes.get`, `Bytes.to_list`, `Bytes.from_list` and the bit functions of `Float`.
- Name resolution hides the new names unless `float-bits` is enabled, as it hides the names of `unsigned-int`.

## Alternatives

- Put the bit functions on `Int64` (`Int64.to_float_bits`). `[lib.api-rules]` places a conversion in the module of the type added later. `Float` is the type whose representation the bits describe, and `Float` already holds the other conversions of floating-point values.
- Return the bits as `UInt64`. That type is experimental, and a program that does not enable `unsigned-int` could not name the result.
- Add only the `Bytes` functions, and keep the bit patterns private. A program that packs a value into an `Array` of `Int`, or that inspects a NaN payload, would still have no way to see the bits.
- Read a binary32 value by converting it in the caller's code. Every packed format would repeat the same handling of subnormals and NaNs.

## Prior art

- Reinterpreting the bits of a floating-point value as an integer of the same width: IEEE 754 `copySign` and the bit-inspection operations; the integer of the same width is the usual carrier when the language has no unsigned type of that width.
- Reading a floating-point value from a byte sequence at an offset, with an explicit endianness: the packed records of binary file formats and of network encodings.

## Open questions

- Whether the 32-bit pattern should also have a form that returns `UInt`, once `unsigned-int` is stable.
- Whether `to_f32_bits` of a signaling NaN, and of a NaN whose payload does not fit in binary32, is the right quieting rule, or whether the payload should be left unspecified.
- Whether `Std.Bytes` should also read and write integers of 16, 32 and 64 bits at an offset, in the same feature or in another.
- Whether conversion between `Int64` and `Float` as numbers (emela-lang/emela#1101) should be proposed together with these bit functions, or kept separate.

## Decision
