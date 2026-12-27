import Cardinal
@_spi(Internal) import Pool
import Testing

@Suite
struct `Pool.Capacity Tests` {

    @Test
    func `a capacity holds the count it was made with`() throws {
        let capacity = try Pool.Capacity(Cardinal(UInt(3)))
        #expect(capacity.value == Cardinal(UInt(3)))
        #expect(capacity == 3)
        #expect(try Pool.Capacity(Pool.Capacity.limit).value == Pool.Capacity.limit)
    }

    @Test
    func `a capacity of zero is refused`() {
        #expect(throws: Pool.Error.capacity(.zero)) {
            _ = try Pool.Capacity(.zero)
        }
    }

    @Test(arguments: [UInt(Int.max) / 256 + 1, UInt(Int.max), .max])
    func `a capacity whose slots no address space holds is refused`(count: UInt) {
        #expect(throws: Pool.Error.capacity(Cardinal(count))) {
            _ = try Pool.Capacity(Cardinal(count))
        }
    }

    #if os(macOS) || os(Linux) || os(Windows)
        @Test
        func `a literal of zero, below zero or above the limit traps`() async {
            await #expect(processExitsWith: .failure) { _ = Pool.Capacity(integerLiteral: 0) }
            await #expect(processExitsWith: .failure) { _ = Pool.Capacity(integerLiteral: -1) }
            await #expect(processExitsWith: .failure) { _ = Pool.Capacity(integerLiteral: Int.max / 256 + 1) }
            #expect(Pool.Capacity(integerLiteral: 1).value == Cardinal(UInt(1)))
            #expect(Pool.Capacity(integerLiteral: Int.max / 256).value == Pool.Capacity.limit)
        }
    #endif
}
