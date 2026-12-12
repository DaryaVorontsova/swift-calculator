import UIKit

enum CalculationError: Error {
    case dividedByZero
    case invalidInput
    case resultOutOfRange
}

enum Operation: String {
    case add = "+"
    case subtract = "-"
    case multiply = "x"
    case divide = "/"

    func calculate(_ number1: Double, _ number2: Double) throws -> Double {
        switch self {
        case .add:
            return number1 + number2
        case .subtract:
            return number1 - number2
        case .multiply:
            return number1 * number2
        case .divide:
            if number2 == 0 {
                throw CalculationError.dividedByZero
            }
            return number1 / number2
        }
    }
}

enum CalculationHistoryItem {
    case number(Double)
    case operation(Operation)
}

class ViewController: UIViewController {
    @IBOutlet weak var label: UILabel!

    @IBOutlet weak var historyButton: UIButton!

    var calculationHistory: [CalculationHistoryItem] = []

    private var awaitingOperand = false
    private var startsNewNumber = false

    var calculations: [Calculation] = []
    private let calculationHistoryStorage = CalculationHistoryStorage()

    private var piCalculator: PiCalculator?

    lazy var numberFormatter: NumberFormatter = {
        let numberFormatter = NumberFormatter()
        numberFormatter.usesGroupingSeparator = false
        numberFormatter.locale = Locale(identifier: "ru_RU")
        numberFormatter.numberStyle = .decimal
        return numberFormatter
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        resetLabelText()
        historyButton.setImage(UIImage(systemName: "clock"), for: .normal)
        historyButton.setPreferredSymbolConfiguration(.init(scale: .large), forImageIn: .normal)
        historyButton.accessibilityLabel = "Прошлые вычисления"
        calculations = calculationHistoryStorage.loadHistory()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    @IBAction func buttonPressed(_ sender: UIButton) {
        guard let buttonText = sender.currentTitle else { return }
        cancelPiCalculation()
        if startsNewNumber {
            resetLabelText()
            startsNewNumber = false
        }
        awaitingOperand = false
        if buttonText == "," && label.text?.contains(",") == true { return }
        if label.text == "0" {
            label.text = buttonText == "," ? "0," : buttonText
        } else {
            label.text?.append(buttonText)
        }
    }

    @IBAction func operationButtonPressed(_ sender: UIButton) {
        guard let buttonText = sender.currentTitle,
              let buttonOperation = Operation(rawValue: buttonText)
        else { return }
        cancelPiCalculation()
        if awaitingOperand, case .operation? = calculationHistory.last {
            calculationHistory[calculationHistory.count - 1] = .operation(buttonOperation)
            return
        }
        guard let labelText = label.text,
              let labelNumber = numberFormatter.number(from: labelText)?.doubleValue,
              labelNumber.isFinite
        else { return }

        calculationHistory.append(.number(labelNumber))
        calculationHistory.append(.operation(buttonOperation))
        resetLabelText()
        awaitingOperand = true
        startsNewNumber = false
    }

    @IBAction func clearButtonPressed() {
        cancelPiCalculation()
        calculationHistory.removeAll()
        resetLabelText()
        awaitingOperand = false
        startsNewNumber = false
    }

    @IBAction func calculateButtonPressed() {
        cancelPiCalculation()
        defer {
            calculationHistory.removeAll()
            awaitingOperand = false
            startsNewNumber = true
        }

        do {
            guard !awaitingOperand,
                  let labelText = label.text,
                  let labelNumber = numberFormatter.number(from: labelText)?.doubleValue,
                  labelNumber.isFinite
            else { throw CalculationError.invalidInput }
            calculationHistory.append(.number(labelNumber))
            let result = try calculate()
            guard result.isFinite else { throw CalculationError.resultOutOfRange }
            label.text = numberFormatter.string(from: NSNumber(value: result))
            let newCalculation = Calculation(expression: calculationHistory, result: result)
            calculations.append(newCalculation)
            calculationHistoryStorage.setHistory(calculation: calculations)
        } catch {
            label.text = "Ошибка"
        }
    }

    @IBAction func showCalculationsList(_ sender: Any) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let history = storyboard.instantiateViewController(withIdentifier: "CalculationsListViewController") as? CalculationsListViewController
        else { return }
        history.calculations = calculations
        navigationController?.pushViewController(history, animated: true)
    }

    func calculate() throws -> Double {
        guard case .number(let firstNumber)? = calculationHistory.first else { throw CalculationError.invalidInput }
        var currentResult = firstNumber

        for index in stride(from: 1, to: calculationHistory.count - 1, by: 2) {
            guard case .operation(let operation) = calculationHistory[index],
                  case .number(let number) = calculationHistory[index + 1]
            else { throw CalculationError.invalidInput }

            currentResult = try operation.calculate(currentResult, number)
        }

        return currentResult
    }

    func resetLabelText() {
        label.text = "0"
    }

    @IBAction func piButtonPressed(_ sender: UIButton) {
        cancelPiCalculation()
        guard let text = label.text,
              text.allSatisfy({ $0.isASCII && $0.isNumber }),
              let precision = Int(text),
              precision <= 10_000
        else {
            label.text = "Ошибка"
            startsNewNumber = true
            return
        }

        let calculator = PiCalculator()
        piCalculator = calculator
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = calculator.calculate(decimalPlaces: precision)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.piCalculator === calculator, let result else { return }
                self.piCalculator = nil
                self.label.text = result
                self.startsNewNumber = true
            }
        }
    }

    private func cancelPiCalculation() {
        piCalculator?.cancel()
        piCalculator = nil
    }
}
