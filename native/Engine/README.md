# Native calculation engine

This target contains no Qt library, framework, plugin, or Qt source. It uses
standard C++, the existing Boost numeric type, macOS ICU and Foundation JSON.
The `Q`-prefixed compatibility value types are small independent implementations
of the operations needed by PhyxCalc. They are not a bundled Qt runtime.

`Core/` is generated from the established desktop engine by `generate_core.py`.
The arithmetic functions, formatting algorithms, Earley parser and definitions
retain their existing implementation. The generator replaces framework imports,
metadata declarations and signal connections with the independent compatibility
layer and direct C++ callbacks. Do not edit generated arithmetic files manually.
`Core/source-hashes.json` records every original source/input used by the port.

The engine includes `phynumeric.h` directly. All calculations remain Boost
Extended with 64 binary significand bits. Results and dataset coordinates cross
the Swift boundary as strings. There is no conversion to Swift `Double` in the
calculation path. Plot views may convert coordinates for screen placement only.
The existing numeric backend's handling of subnormal values is unchanged.

## Build

```sh
python3 native/Engine/generate_core.py
python3 native/Engine/build_engine.py /absolute/path/to/build
```

This builds `libPhyxNativeEngine.a` and `native_engine_cli`. Swift links the archive
with Foundation, `libicucore` and `libc++`. Boost is a compile-time header
dependency. The deployment target is macOS 26.

The CLI accepts newline-delimited JSON on stdin. Alternatively it accepts the
same expressions and `--precision`/`--decimal-separator` flags as the desktop
`calculator_cli`, and emits exactly matching calculation records for parity tests.

## C interface

`PhyxEngine.h` exposes create, request, free and destroy functions. Each handle
owns an independent document calculator. Calls are serialized internally and can
run on a worker thread. The returned UTF-8 JSON buffer must be released using
`phyx_engine_free`. No C++ object or numeric representation crosses this ABI.

Request operations:

- `evaluate`: `text`, `reset` (default true). Reset loads standard definitions and
  durable custom units before calculating a complete document. With reset false,
  calculation state is retained for submitted expressions; an empty submission
  terminates an active list. Response includes the calculated `transcript` and
  output `events` with the original `=` and `=> ` prefixes.
- `evaluateLine`: full document `text`, zero-based `line`, `advance` (default true),
  optional original UTF-16 `caret` position (defaults to the beginning of the line).
  Evaluates only that line using full multiline-comment context and existing
  calculator state. Returns the complete transcript and UTF-16 `caret` offset.
- `configure`: apply settings and/or validated custom units without discarding
  variables, the last result, or list state.
- `snapshot`: variables, constants, units, functions, datasets and precision.
- `reset`: discard calculation state and reload standard/custom definitions.
- `validateUnits`: validate a candidate `customUnits` array without installing it.
- `validateUnit`: validate an additional `unit` against the supplied or current
  custom-unit list, without installing it.
- `record`: evaluate one expression and return the desktop CLI's exact record.

Optional `settings` fields are `precision` (1–21), `decimalSeparator`
(`auto`, `comma`, `point`), `unitMode` (1–3), `prefixMode` (1–2), `format`
(`g`, `e`, `f`, also uppercase), `imaginaryUnit` (`i`, `j`), `fractions` and
`language` (`de`, `en`). Native GUI defaults are supplied by the application.
Custom units contain `name`, `symbol`, `definition`; the complete candidate list
is validated before any new unit is installed in a live calculator.

Catalog values are strings. Dataset `points` contain `x`, `y`, `imagX`, `imagY`
strings; `columns` retain all complex values and `units` identifies each column.
Error `start`/`end` and `caret` offsets use UTF-16, matching both the original
parser and native NSTextView. `events.line` refers to the calculated document's
zero-based block number at evaluation time, including preceding result blocks.

Optional Qt comparisons exercise a second build of the same corrected sources.
Use [the Pascal comparison and fixtures](../../docs/Kompatibilitaet.md) for
independent reference checks of the historical language. Both apps use the
same native engine. The compatibility tests are separate executables.
