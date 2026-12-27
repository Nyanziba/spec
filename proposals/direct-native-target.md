---
title: Direct machine-code and assembly build target
authors: [Nyanziba]
status: draft
issue:
touches: [target, target.impl-hint, target.asm (new), target.asm.output (new), target.asm.run (new), target.asm.external (new), target.asm.unsupported (new), module.name, module.pome, ext.decl, cmd.build, cmd.doctor, cmd.compiler, cmd.test.target, cmd.test.out-dir, open.list, diag.list]
requires: []
related: [native-target]
---

# Direct machine-code and assembly build target

## Summary

Add a build target `asm` that compiles Emela directly to machine code and emits a standalone native executable for Linux x86_64, Linux aarch64, macOS arm64, and Windows x86_64, without invoking a C compiler or an external assembler. It follows every semantic rule of `[target]` and `[dyn]`, writes its executable to `target/emela/asm/main` (`main.exe` on Windows), and leaves the existing C-based `native` target unchanged while a direct machine-code backend matures.

## Motivation

The existing `native` target (`[target.native]`) emits C11 and invokes an external C compiler (`cc`) and the headers and C library of the build machine (`[target.native.cc]`). That design has three costs:

- Building a native executable requires installing and configuring a host C11 toolchain (`cc`, system C headers, `EMELA_CC`, `EMELA_CC_ARGS`).
- Compile times and code-generation predictability depend on an external C compiler, and flags passed through `EMELA_CC_ARGS` can break target parity (`[target]`).
- Developing and validating a low-level backend that emits machine code directly (or generates assembly and assembles it without C)—including a compiler backend written in pure Emela—has no target entry point in the specification, CLI, `Pome.toml`, or `emela compiler emit`.

When `c` was renamed to `native` (`native-target`), C emission was intentionally kept as an implementation detail so that machine-code generation without C could arrive later. Adding a dedicated build target `asm` lets a direct machine-code and assembly compiler be specified, tested against the conformance suite alongside `js`, `wasm`, and `native`, and iterated on without disrupting users who rely on `native` and `@external(c, "./file.c", ...)`.

## Proposal

### Syntax

No language syntax changes.

`Pome.toml` accepts `"asm"` in `[build].target` and `[pome].targets`, and the CLI accepts `--target asm` on `emela build`, `emela run`, `emela test`, `emela doctor`, and `emela compiler emit`.

### Meaning

#### Target overview (`[target]`, `[target.asm]`)

- `asm` is added as a fourth build target alongside `js`, `wasm`, and `native`. Like `native`, it is a Tier 2 target: it MUST satisfy every rule in Chapter 16 (`[target.number]`, `[target.string]`, `[target.tail-call]`) and Chapter 14 (`[dyn]`), and pass the conformance test suite for supported constructs, while new features MAY arrive later than on Tier 1.
- The `asm` target makes a standalone native executable directly by encoding machine code and emitting the platform executable format (ELF on Linux x86_64 and Linux aarch64, PE on Windows x86_64, Mach-O with embedded ad-hoc `LC_CODE_SIGNATURE` on macOS arm64), without emitting C and without invoking a C compiler, an external assembler, an external linker, or an external code signer.
- Platform coverage of `asm` is separate from `[open.list]` #39, which tracks additional platforms for the C-based `native` target.
- `EMELA_CC` and `EMELA_CC_ARGS` are not read by the `asm` target.
- Supported platforms for `asm` are:
  - Linux on x86_64
  - Linux on aarch64 (including 64-bit ARM single-board computers such as Raspberry Pi 4, Raspberry Pi 5, and Orange Pi)
  - macOS on arm64
  - Windows on x86_64
- The observable executable file is `main` on Linux and macOS, and `main.exe` on Windows.
- Emela source remains platform-independent; the same program MUST produce the same observable results across all supported platforms.
- Arithmetic, overflow, division by zero, `INT_MIN / -1`, shift-count bounds, Float conversions and formatting, string grapheme/code-point semantics, strict left-to-right evaluation, self tail-call optimization, `with`/`init`/`release` unwinding, and defect propagation MUST match `[target]` and `[dyn]`.
- Memory representation, register allocation, instruction selection, calling conventions, executable container layout (ELF, Mach-O, PE), and any internal assembly representation or diagnostic files are implementation-defined (`[target.unspecified]`).

#### Output and running (`[target.asm.output]`, `[target.asm.run]`)

- The default output directory is `target/emela/asm` for `emela build` and `emela run`, and `target/emela/test-asm` for `emela test`. `--out-dir` overrides it.
- The observable output file in the output directory is the executable `main` (`main.exe` on Windows). Any intermediate assembly or object files written beside it are implementation-defined.
- If the entry point has no `main`, `emela build --target asm` produces an executable that does nothing and exits with code 0.
- `emela run --target asm` runs the executable with the arguments after `--` (`Args.list` returns the program arguments after the executable name), inherits standard input, handles writes to a closed standard output by unwinding and exiting with exit code 141 without writing to standard error (ignoring `SIGPIPE` on POSIX platforms and handling broken-pipe errors on Windows), discards writes to a closed standard error, flushes standard output and standard error before exiting with `ExitCode`, prints `error: <value>` (exit 1), `defect: <message>` (exit 101), or `interrupted` (exit 130) to standard error, and supports `EMELA_LEAK_CHECK` (exit 99 when live allocations remain).
- `emela test --target asm` runs the selected test functions in order in one process, with the same reporter formats and exit codes as `[cmd.test]`.

#### External functions, exports, and unsupported constructs (`[target.asm.external]`, `[target.asm.unsupported]`, `[ext.decl]`)

- Only constructs reachable from the entry point are checked; unreachable unsupported constructs are not compile errors.
- Because `asm` does not invoke a C compiler, it has no user `@external` language yet: any user-declared `@external` function reachable from the entry point is a compile error (E5001).
- Bundled standard-library effects and runtime hooks (`Std.Process`, `Std.Console`, `Std.FileSystem`, `Std.Env`, `Std.Clock`, `Std.Random`, and so on) are bound directly by the `asm` target's runtime and platform interface rather than via `@external(asm, ...)` annotations. Any bundled standard-library operation not yet implemented for `asm` is E5001 when reachable.
- `@entry(Http.serve)` is a compile error on `asm` (E5203).
- `@export` is not supported on `asm` yet.
- `--profile` remains restricted to `--target native` for now (`[cmd.profile]`).

#### Tooling (`[cmd.build]`, `[cmd.doctor]`, `[cmd.compiler]`, `[cmd.test.target]`, `[cmd.test.out-dir]`)

- `emela doctor` lists `asm` after `wasm`. When the target emits machine code directly with no external toolchain, `programs` is empty and the target passes without external dependencies.
- `emela compiler emit --target asm` writes the output to `output.dir` with `target: "asm"`, `entry: "main"` (`"main.exe"` on Windows), `cc: null`, `wasmtime: null`, and `packages: null`.

### Typing rules

No changes to the type and effect system. Reachability checking for `@external` (E5001) and `[pome].targets` checking (E2307) apply to `asm` in the same way as to the other build targets.

## Diagnostics

- [ ] E2302 (`[diag.list]`): update the expected target list in the note to `` `js`, `native`, `wasm`, `asm` ``.
- [ ] E5203 (`[diag.list]`): apply to target `asm` as well as `native` for `@entry(Http.serve)`.
- [ ] No new diagnostic codes are required in this draft; whether unsupported `@export` or assembly-stage failures need dedicated codes is listed in Open questions.

## Compatibility

Additive change. Existing programs, `Pome.toml` manifests, and builds targeting `js`, `native`, or `wasm` are unaffected.

- `emela doctor --format json` adds an entry for `asm` to `targets`, which is compatible with existing consumers that match by `target`.
- Pomes that omit `[pome].targets` continue to cover all targets; Pomes that explicitly list `targets = ["js", "native", "wasm"]` do not include `asm` unless updated.

## Implementation

- CLI argument parsing (`emela-cli`) and manifest parsing (`emela-driver`): accept `asm` in `--target`, `[build].target`, and `[pome].targets`, and configure `target/emela/asm` and `target/emela/test-asm`.
- `emela-driver`: wire reachability checks (E5001, E5203), `emela doctor`, and `emela compiler emit` for `asm`.
- Code generation backend: lower the low-level IR directly to machine code or assembly for Linux x86_64 (ELF), Linux aarch64 (ELF, targeting 64-bit ARM devices such as Raspberry Pi 4/5 and Orange Pi), macOS arm64 (Mach-O), and Windows x86_64 (PE), paired with the target runtime. An experimental compiler prototype generating machine code directly in pure Emela is under development externally and will validate the encoding, runtime ABI, and parity tests.
- Parity tests: run the pure-language and `dbg` test suite (`crates/emela-driver/tests/parity.rs`) against `asm` to verify identical observable behavior across `js`, `wasm`, `native`, and `asm`.

## Alternatives

- **Replace C emission inside `--target native` immediately.** Rejected for now because `native` promises C11 compilation of user `@external(c, "./file.c", ...)` sources, `emela.h`, `EMELA_CC`, `EMELA_CC_ARGS`, and `--profile`. Switching `native` directly would either break C host sources or require embedding a C compiler. Introducing `asm` first lets the direct backend prove parity before deciding whether `native` should later adopt direct code generation when no C sources are present.
- **Emit assembly text only and require an external C compiler (`cc`) to assemble and link.** Rejected as the target definition because requiring `cc` keeps the external C toolchain dependency that motivates a direct backend. Whether an implementation MAY invoke a platform assembler/linker internally is tracked in Open questions.
- **Compile through WebAssembly and an AOT Wasm compiler.** Rejected because the goal is direct native machine-code and assembly generation with a native runtime and without a WASI sandbox layer.

## Prior art

- **Direct machine-code generation without an external C compiler**: Go's compiler (`gc`) emits architecture-specific machine code and object files directly and links them with its own linker, avoiding a C compiler unless C FFI (`cgo`) is used.
- **Self-contained native backends alongside a C backend**: Zig provides direct machine-code backends alongside LLVM and C emission so that builds can run without an external C compiler while keeping a fallback backend during bring-up.
- **Tiered target stability**: Rust classifies targets by tier so that new backends can meet the same language semantics while maturing their platform coverage and tooling independently of Tier 1 targets.

## Open questions

- **Target name**: Should the build target be named `asm`, `machine`, `direct`, or exposed as a backend mode of `native` (for example, when no C host files are present)?
- **Direct machine-code emission and optional assembly inspection**: The target emits an executable binary directly (no external C compiler or external assembler). Should an optional flag (such as `--emit-asm`) also be specified to dump human-readable assembly for debugging, or should only the executable `main` (`main.exe` on Windows) be observable?
- **OS interface and macOS dynamic `libSystem` linking**: Linux x86_64 and Linux aarch64 emit static ELF executables using Linux system calls directly, Windows x86_64 emits PE32+ executables importing Win32 system DLLs (such as `kernel32.dll`), and macOS arm64 emits Mach-O executables with an embedded SHA-256 ad-hoc `LC_CODE_SIGNATURE` so all four platforms require zero external tools (`emela doctor` reports `programs: []`). For full `Std.*` coverage on macOS arm64, should the emitter emit `LC_DYLD_CHAINED_FIXUPS` stubs to `libSystem.B.dylib` directly to preserve zero external tools, or permit invoking a platform linker when linking dynamic libraries?
- **Experimental gating**: Should `--target asm` start behind an experimental feature flag (`[intro.experimental]`) before becoming a stable build target?
- **User `@external` and `@export`**: Should user `@external` remain unsupported (E5001) on `asm`, or should `asm` support link-time C ABI symbols (`@external(c, "name")` without `.c` files) or a dedicated low-level `@external` language? Should `@export` have a dedicated diagnostic code while unsupported?
- **Integrating a pure-Emela backend**: If the direct machine-code / assembler backend is implemented in pure Emela rather than as a Rust crate in `emela-lang/emela`, how should `emela build --target asm` and `emela compiler emit` interface with it?
- **Cross-compilation**: Because direct machine-code emission does not depend on a host C compiler or C headers, building for Linux aarch64 (such as Raspberry Pi 4/5 and Orange Pi) or Windows x86_64 from another host machine is feasible. Should `asm` start host-only (matching `[target.native]`), or add an option to select the target OS and CPU architecture?
- **Windows-specific runtime details**: On Windows x86_64, command-line argument splitting, UTF-16 console/filesystem path conversion, and exit-code / broken-pipe behavior need to align with `[api.std.process]` and `[api.std.file-system]`. Which details belong in `[target.asm]` versus shared platform rules when Windows support arrives?

## Decision
