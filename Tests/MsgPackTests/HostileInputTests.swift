// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import Testing
import MsgPack

/// RFC-0055: hostile input throws instead of crashing.
@Suite("Hostile input")
struct HostileInputTests {
    /// `depth` nested one-element fixarrays around `0`.
    static func arrays(_ depth: Int) -> Bytes {
        Bytes(ContiguousArray(repeating: 0x91, count: depth) + [0x00])
    }

    @Test("the default limit is 128 levels")
    func defaultLimit() throws(MsgPackError) {
        _ = try MsgPack.decode(Self.arrays(MsgPack.defaultMaxDepth))
        #expect(throws: MsgPackError.nestingTooDeep(offset: 128)) { try MsgPack.decode(Self.arrays(129)) }
    }

    @Test("a million levels throw instead of overflowing the stack")
    func hostileDepth() {
        #expect(throws: MsgPackError.nestingTooDeep(offset: 128)) { try MsgPack.decode(Self.arrays(1_000_000)) }
        // Maps (0x81, key 0) count too.
        let maps = Bytes(Array(repeating: [0x81, 0x00] as [UInt8], count: 500_000).flatMap { $0 } + [0x00])
        #expect(throws: MsgPackError.nestingTooDeep(offset: 256)) { try MsgPack.decode(maps) }
        // array32 headers nest the same way.
        let wide = Bytes(Array(repeating: [0xDD, 0x00, 0x00, 0x00, 0x01] as [UInt8], count: 200_000).flatMap { $0 } + [0x00])
        #expect(throws: MsgPackError.nestingTooDeep(offset: 640)) { try MsgPack.decode(wide) }
    }

    @Test("maxDepth is configurable; 0 allows scalars only")
    func custom() throws(MsgPackError) {
        #expect(try MsgPack.decode(Bytes([0x01]), maxDepth: 0) == .uint(1))
        #expect(throws: MsgPackError.nestingTooDeep(offset: 0)) { try MsgPack.decode(Bytes([0x90]), maxDepth: 0) }
        _ = try MsgPack.decode(Self.arrays(3), maxDepth: 3)
    }

    @Test("depth is released when a container closes")
    func siblings() throws(MsgPackError) {
        // [[0], [0], ... 1000 times] at maxDepth 2.
        var wire: [UInt8] = [0xDC, 0x03, 0xE8]
        for _ in 0..<1000 { wire += [0x91, 0x00] }
        guard case .array(let items) = try MsgPack.decode(Bytes(wire), maxDepth: 2) else {
            Issue.record("expected an array"); return
        }
        #expect(items.count == 1000)
    }

    @Test("declared counts and lengths beyond the input throw before allocating", arguments: [
        [0xDD, 0xFF, 0xFF, 0xFF, 0xFF],  // array32, 2^32-1 items
        [0xDF, 0xFF, 0xFF, 0xFF, 0xFF],  // map32, 2^32-1 entries
        [0xDC, 0xFF, 0xFF],              // array16, 65535 items
        [0xDE, 0xFF, 0xFF],              // map16, 65535 entries
        [0xC6, 0xFF, 0xFF, 0xFF, 0xFF],  // bin32, 2^32-1 bytes
        [0xDB, 0xFF, 0xFF, 0xFF, 0xFF],  // str32, 2^32-1 bytes
        [0xC9, 0xFF, 0xFF, 0xFF, 0xFF, 0x01],  // ext32, 2^32-1 bytes
        [0x92, 0x00],                    // fixarray of 2, one present
        [0x81, 0x00],                    // fixmap of 1, value missing
    ] as [[UInt8]])
    func oversizedCounts(wire: [UInt8]) {
        #expect {
            try MsgPack.decode(Bytes(wire))
        } throws: { error in
            guard case .truncated = error as? MsgPackError else { return false }
            return true
        }
    }
}
