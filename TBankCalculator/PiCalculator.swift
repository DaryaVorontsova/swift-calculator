import Foundation

final class PiCalculator {
    private let lock = NSLock()
    private var cancelled = false

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    private var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func calculate(decimalPlaces: Int) -> String? {
        guard decimalPlaces >= 0 else { return nil }

        let count = decimalPlaces + 1
        var guardDigits = 8
        while !isCancelled {
            guard let digits = spigotDigits(count + guardDigits) else { return nil }
            let prefix = digits.prefix(count)
            let suffix = digits.dropFirst(count)
            if suffix.contains(where: { $0 != 9 }) {
                let whole = String(prefix[0])
                let fraction = prefix.dropFirst().map(String.init).joined()
                return fraction.isEmpty ? whole : whole + "," + fraction
            }
            guardDigits *= 2
        }
        return nil
    }

    private func spigotDigits(_ count: Int) -> [Int]? {
        let length = count * 10 / 3 + 1
        var remainders = Array(repeating: 2, count: length)
        var heldDigit = 0
        var heldNines = 0
        var digits: [Int] = []

        for _ in 0..<count {
            guard !isCancelled else { return nil }
            var carry = 0
            for index in stride(from: length, through: 1, by: -1) {
                let value = 10 * remainders[index - 1] + carry * index
                remainders[index - 1] = value % (2 * index - 1)
                carry = value / (2 * index - 1)
            }
            remainders[0] = carry % 10
            carry /= 10

            if carry == 9 {
                heldNines += 1
            } else if carry == 10 {
                digits.append(heldDigit + 1)
                digits.append(contentsOf: repeatElement(0, count: heldNines))
                heldDigit = 0
                heldNines = 0
            } else {
                digits.append(heldDigit)
                heldDigit = carry
                digits.append(contentsOf: repeatElement(9, count: heldNines))
                heldNines = 0
            }
        }

        digits.append(heldDigit)
        digits.append(contentsOf: repeatElement(9, count: heldNines))
        return Array(digits.dropFirst())
    }
}
