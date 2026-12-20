# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.4.0] - 2026-12-20

### Security
- `MsgPack.decode` limits nesting to `MsgPack.defaultMaxDepth` (128) levels of arrays and maps (RFC-0055). Before, the decoder recursed once per level with no limit, so 200 KB of `0x91` crashed the process with a stack overflow. Deeper input now throws `MsgPackError.nestingTooDeep(offset:)`.
- A declared array or map count larger than the remaining input now throws `truncated` before anything is allocated. Before, a 5-byte header (`DD FF FF FF FF` or `DF FF FF FF FF`) made the decoder reserve 2^32 elements and abort.

### Added
- `MsgPack.decode(_:maxDepth:)` and `MsgPack.defaultMaxDepth`.
- `MsgPackError.nestingTooDeep(offset:)`. **Source-breaking** for an exhaustive `switch` over `MsgPackError`: add the case or a `default:`. `MsgPackError` is now documented as non-frozen.

## [0.3.0] - 2026-12-20

### Changed
- Depends on swift-bytes 1.0 (was 0.x), so the package can share a build with the rest of the ecosystem (RFC-0054). In SwiftPM, `from: "0.1.0"` stops below 1.0.0. The 1.0 APIs match the last 0.x, so nothing else changes.
- Minimum toolchain raised to Swift 6.4 (`swift-tools-version: 6.4`), per [RFC-0044](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0044-swift-6.4-toolchain-floor.md). CI now builds and tests on Swift 6.4 on macOS and Linux. No source or API changes.

## [0.2.0] - 2026-05-10

### Added
- `MsgPackValue.timestamp(_ instant: Time.Instant) -> MsgPackValue` — build a MessagePack timestamp ext-type (id `−1`) value from a `Time.Instant`. Picks the shortest valid wire form: timestamp32 (4-byte) for whole-second positive-only instants up to year 2106, timestamp64 (8-byte) for sub-second instants up to year 2514, timestamp96 (12-byte) for everything else including pre-epoch.
- `MsgPackValue.asTimestamp: Time.Instant?` — decode a timestamp ext-type back into a `Time.Instant`. Returns `nil` for non-`ext(-1)` values or malformed payloads. Recognises all three wire formats per the spec.
- 10 new tests covering encode-format selection, round-trips through all three wire forms, pre-epoch instants, full `MsgPack.encode → decode` round-trip, and malformed-payload handling.

### Dependencies
- New: `swift-time` 0.1.0 — for the `Time.Instant` type used by the timestamp helpers.

### Migration
- Additive only. v0.1 consumers continue to work unchanged. Timestamp ext-type values still parse to `MsgPackValue.ext(-1, Bytes)`; the new `asTimestamp` getter is available alongside the raw form for opt-in adoption.

## [0.1.0] - 2026-05-09

### Added
- `MsgPackValue` value type (Sendable, Equatable) covering the 11 MessagePack wire types: `nil`, `bool`, `int`, `uint`, `float32`, `float64`, `string`, `binary`, `array`, `map`, `ext`.
- `MsgPackValue.MapEntry` for ordered, any-keyed map entries.
- `MsgPack.encode(_:) -> Bytes` — encoder that picks the shortest representation for each value (positive fixint over uint8 over uint16, etc.).
- `MsgPack.decode(_:) throws(MsgPackError) -> MsgPackValue` — recursive-descent decoder over the format-byte ladder; strict UTF-8 validation; rejects reserved `0xC1`; reports trailing bytes via `.trailingBytes`.
- `MsgPackError` typed-throws enum (`truncated`, `reservedFormatByte`, `invalidUTF8`, `malformedMap`, `trailingBytes`).

### Dependencies
- `swift-bytes` 0.1.0 — input/output buffer.

### Limitations (out of scope for v0.1)
- `Codable` bridging — deliberately excluded; Foundation-free + non-Codable is the differentiator.
- Streaming partial decode. v0.1 takes a single full `Bytes` payload.
- Timestamp ext-type semantic interpretation. Ext-type `-1` payloads pass through as raw bytes pending a Foundation-free date type (RFC-0010).
- The deprecated pre-2013 raw-string format. Decoder recognizes only the modern str8/str16/str32 formats.
