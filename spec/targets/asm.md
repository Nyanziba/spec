# 16.9 The direct native target `[target.asm]`

The `asm` target makes a native executable for the machine that runs the compiler by generating machine code directly, or by generating assembly and assembling it into an executable, without emitting C or invoking a C compiler. It does not build for another OS or CPU. Passing `--target asm` to `emela build`, `emela run` or `emela test` builds for this target.

- The meaning of numbers, strings, tail calls and dynamic semantics follows `[target.number]`, `[target.string]`, `[target.tail-call]` and `[dyn]`. `+`, `-`, `*` and unary minus on Int and Int64 wrap around in two's complement, `+`, `-` and `*` on UInt8, UInt and UInt64 wrap around modulo 2^n, division by zero is a defect, `-2147483648 / -1` wraps around (the remainder is 0), and a negative shift amount is a defect.
- The supported platforms are Linux on x86_64, Linux on aarch64, macOS on arm64 and Windows on x86_64.
- `EMELA_CC` and `EMELA_CC_ARGS` are not read by the `asm` target.
- Emela source has no construct that depends on the OS or CPU, and a program has the same meaning on every supported platform.
- Instruction selection, register allocation, calling conventions, memory layout, executable format (ELF, Mach-O, PE), and whether the compiler emits machine code directly or emits assembly and assembles it are implementation-defined (`[target.unspecified]`).

## 16.9.1 Output `[target.asm.output]`

- The output directory is `target/emela/asm` for `emela build` and `emela run`, and `target/emela/test-asm` for `emela test` (both under the directory of the project or of the single file, `[module.name]`). The test output does not overwrite the output of a normal build.
- The output directory contains the following file.

  | File | Contents |
  |---|---|
  | `main` (`main.exe` on Windows) | The executable |

- The output directory MAY also contain implementation-defined intermediate files, such as generated assembly or object files. Their names and contents are not specified.
- If the entry point has no main, the executable does nothing and exits with exit code 0.

## 16.9.2 Running `[target.asm.run]`

- `emela run --target asm` starts the executable (`main`, or `main.exe` on Windows) in the output directory. It passes the arguments after `--`, and the program inherits standard input. `Args.list` of SystemArgs returns the arguments passed after the program name (`[api.std.process]`). The exit code is as in `[cmd.build]`.
- An error or a defect that reaches the entry point is printed to standard error, as `error: <value>` or `defect: <message>`, and the program exits with exit code 1 or 101 (`[dyn.error]`, `[error.defect]`).
- On POSIX platforms, the executable ignores SIGPIPE. On all supported platforms, a write to a closed standard output or standard error is handled as in `[api.std.process]`: for standard output, the program unwinds and exits with exit code 141, writing nothing to standard error; for standard error, the write is discarded and the program continues.
- When `main` returns an `ExitCode` (`[dyn.error]`), the executable exits with its exit code, after standard output and standard error are flushed.
- `emela test --target asm` runs the selected test functions in order, in one process of one executable. State (the values of evaluated consts, for example) carries over between tests. The output of results and the exit code are as in `[test.command]`, and the result of each test is one of success, error or defect.
- If the environment variable `EMELA_LEAK_CHECK` is not empty, the executable checks at exit whether any allocations have not been freed yet. If there are, it prints `emela: leak check: <count> allocations are still live` to standard error and exits with exit code 99.

## 16.9.3 External functions and exports `[target.asm.external]`

- The `asm` target does not invoke a C compiler and has no user `@external` language yet (`[ext.decl]`). Any user-declared `@external` function reachable from the entry point is a compile error (E5001).
- Bundled standard-library effects are provided directly by the target's runtime and platform interface. A bundled standard-library operation whose host binding is not implemented for the `asm` target is E5001 when reachable from the entry point.
- `@export` is not supported on the `asm` target yet.

## 16.9.4 Constructs not supported yet `[target.asm.unsupported]`

Only the functions reachable from the entry point are checked. Unreachable ones are not a compile error even if they contain unsupported constructs.

- Any reachable external function without a binding provided by the `asm` runtime is E5001 (`[target.asm.external]`).
- HTTP services (`[lib.http-service]`). `@entry(Http.serve)` is a compile error when the target is `asm` (E5203).
- Profiling builds (`--profile`) are not supported on the `asm` target yet (`[cmd.profile]`).
