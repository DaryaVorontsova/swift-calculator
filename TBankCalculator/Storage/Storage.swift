import Foundation

struct Calculation {
    let expression: [CalculationHistoryItem]
    let result: Double
}

extension Calculation: Codable {}

enum CalculationHistoryItemError: Error {
    case itemNotFound
}

extension CalculationHistoryItem: Codable {
    private enum CodingKeys: String, CodingKey {
        case number
        case operation
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .number(let number):
            try container.encode(number, forKey: .number)
        case .operation(let operation):
            try container.encode(operation.rawValue, forKey: .operation)
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let number = try container.decodeIfPresent(Double.self, forKey: .number) {
            self = .number(number)
        } else if let value = try container.decodeIfPresent(String.self, forKey: .operation),
                  let operation = Operation(rawValue: value) {
            self = .operation(operation)
        } else {
            throw CalculationHistoryItemError.itemNotFound
        }
    }
}

class CalculationHistoryStorage {
    private static let calculationHistoryKey = "calculationHistoryKey"

    func setHistory(calculation: [Calculation]) {
        if let encoded = try? JSONEncoder().encode(calculation) {
            UserDefaults.standard.set(encoded, forKey: Self.calculationHistoryKey)
        }
    }

    func loadHistory() -> [Calculation] {
        guard let data = UserDefaults.standard.data(forKey: Self.calculationHistoryKey) else { return [] }
        return (try? JSONDecoder().decode([Calculation].self, from: data)) ?? []
    }
}
