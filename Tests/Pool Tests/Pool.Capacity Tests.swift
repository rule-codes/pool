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
    }

    @Test
    func `a capacity of zero is refused`() {
        #expect(throws: Pool.Error.capacity(.zero)) {
            _ = try Pool.Capacity(.zero)
        }
    }
}
