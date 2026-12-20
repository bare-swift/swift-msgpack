// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes

/// Sendable, Foundation-free MessagePack encoder + decoder.
///
/// Wire format: <https://github.com/msgpack/msgpack/blob/master/spec.md>.
///
/// `MsgPack.encode(_:)` round-trips a ``MsgPackValue`` to `Bytes`;
/// `MsgPack.decode(_:)` parses `Bytes` back into a ``MsgPackValue``.
/// The decoder rejects truncated input, the reserved `0xC1` format byte,
/// and length-mismatched containers via ``MsgPackError``.
public enum MsgPack: Sendable {
    /// Encode a ``MsgPackValue`` to its MessagePack wire form.
    public static func encode(_ value: MsgPackValue) -> Bytes {
        var out = Bytes(reservingCapacity: 32)
        Encoder.encode(value, into: &out)
        return out
    }

    /// The nesting limit that ``decode(_:)`` applies: 128 levels of arrays
    /// and maps (RFC-0055).
    public static let defaultMaxDepth = 128

    /// Decode a MessagePack-encoded `Bytes` payload into a ``MsgPackValue``,
    /// allowing at most ``defaultMaxDepth`` levels of nested arrays and maps.
    ///
    /// Deeper input throws ``MsgPackError/nestingTooDeep(offset:)`` instead of
    /// exhausting the stack, and an array or map count larger than the
    /// remaining input throws ``MsgPackError/truncated(needed:available:)``
    /// before anything is allocated.
    public static func decode(_ bytes: Bytes) throws(MsgPackError) -> MsgPackValue {
        try decode(bytes, maxDepth: defaultMaxDepth)
    }

    /// Decode a MessagePack-encoded `Bytes` payload into a ``MsgPackValue``,
    /// allowing at most `maxDepth` levels of nested arrays and maps.
    ///
    /// The decoder recurses once per level, so keep `maxDepth` well within the
    /// thread's stack; a few thousand is safe on default stacks.
    public static func decode(_ bytes: Bytes, maxDepth: Int) throws(MsgPackError) -> MsgPackValue {
        var cursor = 0
        let value = try Decoder.decode(bytes, cursor: &cursor, depth: 0, maxDepth: maxDepth)
        if cursor != bytes.count {
            throw .trailingBytes(consumed: cursor, total: bytes.count)
        }
        return value
    }
}
