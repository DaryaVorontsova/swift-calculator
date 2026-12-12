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

protocol LongPressViewProtocol {
    var shared: UIView { get }
    func startAnimation()
    func stopAnimation()
}

class ViewController: UIViewController, LongPressViewProtocol {
    @IBOutlet weak var label: UILabel!

    @IBOutlet weak var historyButton: UIButton!
    @IBOutlet private weak var copyPiButton: UIButton!

    var calculationHistory: [CalculationHistoryItem] = []

    private var awaitingOperand = false
    private var startsNewNumber = false
    private var displayedResult: Double?

    var calculations: [Calculation] = []
    private let calculationHistoryStorage = CalculationHistoryStorage()

    private var piCalculator: PiCalculator?

    private let alertView = AlertView()

    let shared = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    private var pressAnimator: UIViewPropertyAnimator?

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
        alertView.alertText = "Вы нашли пасхалку!"
        alertView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(closeAlert)))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        (UIApplication.shared.delegate as? LongPressGestureAdder)?.addGestureRecognizer()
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
            setDisplay(buttonText == "," ? "0," : buttonText)
        } else if let text = label.text {
            setDisplay(text + buttonText)
        }
        if label.text == "3,141592" {
            animateAlert()
        }
        sender.animateTap()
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
        guard let number = displayedNumber(), number.isFinite else { return }

        calculationHistory.append(.number(number))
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
                  let number = displayedNumber(),
                  number.isFinite
            else { throw CalculationError.invalidInput }
            calculationHistory.append(.number(number))
            let result = try calculate()
            guard result.isFinite else { throw CalculationError.resultOutOfRange }
            setDisplay(numberFormatter.string(from: NSNumber(value: result)), result: result)
            let newCalculation = Calculation(expression: calculationHistory, result: result)
            calculations.append(newCalculation)
            calculationHistoryStorage.setHistory(calculation: calculations)
        } catch {
            setDisplay("Ошибка")
            label.shake()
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
        setDisplay("0")
    }

    private func setDisplay(_ text: String?, result: Double? = nil, canCopyPi: Bool = false) {
        label.text = text
        displayedResult = result
        copyPiButton.isHidden = !canCopyPi
        if canCopyPi {
            copyPiButton.setTitle("Скопировать π", for: .normal)
        }
    }

    private func displayedNumber() -> Double? {
        if let displayedResult { return displayedResult }
        guard let text = label.text else { return nil }
        return numberFormatter.number(from: text)?.doubleValue
    }

    @IBAction func piButtonPressed(_ sender: UIButton) {
        cancelPiCalculation()
        guard let text = label.text,
              text.allSatisfy({ $0.isASCII && $0.isNumber }),
              let precision = Int(text),
              precision <= 10_000
        else {
            setDisplay("Ошибка")
            startsNewNumber = true
            return
        }

        copyPiButton.isHidden = true
        let calculator = PiCalculator()
        piCalculator = calculator
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = calculator.calculate(decimalPlaces: precision)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.piCalculator === calculator, let result else { return }
                self.piCalculator = nil
                self.setDisplay(result, canCopyPi: true)
                self.startsNewNumber = true
            }
        }
    }

    @IBAction private func copyPiResult() {
        guard !copyPiButton.isHidden, let result = label.text else { return }
        UIPasteboard.general.string = result
        copyPiButton.setTitle("Скопировано", for: .normal)
        UIAccessibility.post(notification: .announcement, argument: "Число π скопировано")
    }

    private func cancelPiCalculation() {
        piCalculator?.cancel()
        piCalculator = nil
    }

    private func animateAlert() {
        guard alertView.superview == nil else { return }
        alertView.frame.size = CGSize(width: view.bounds.width - 40, height: 100)
        alertView.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        alertView.alpha = 0
        view.addSubview(alertView)

        UIView.animateKeyframes(withDuration: 2, delay: 0.5) {
            UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.5) {
                self.alertView.alpha = 1
            }
            UIView.addKeyframe(withRelativeStartTime: 0.5, relativeDuration: 0.5) {
                self.alertView.center = CGPoint(x: self.label.center.x, y: self.label.center.y - self.alertView.bounds.height)
            }
        }
    }

    @objc private func closeAlert() {
        alertView.removeFromSuperview()
    }

    @objc func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began:
            startAnimation()
        case .ended, .cancelled, .failed:
            stopAnimation()
        default:
            break
        }
    }

    func startAnimation() {
        guard shared.superview == nil else { return }
        shared.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        shared.layer.cornerRadius = shared.bounds.width / 2
        shared.backgroundColor = .systemBlue
        shared.isUserInteractionEnabled = false
        shared.alpha = 0.7
        shared.transform = CGAffineTransform(scaleX: 0.25, y: 0.25)
        view.addSubview(shared)

        let animator = UIViewPropertyAnimator(duration: 1.5, curve: .easeOut) {
            self.shared.alpha = 0.2
            self.shared.transform = CGAffineTransform(scaleX: 2.5, y: 2.5)
        }
        pressAnimator = animator
        animator.startAnimation()
    }

    func stopAnimation() {
        if let pressAnimator, pressAnimator.state == .active {
            pressAnimator.stopAnimation(true)
        }
        pressAnimator = nil
        shared.removeFromSuperview()
    }
}

extension UILabel {
    func shake() {
        let animation = CABasicAnimation(keyPath: "position")
        animation.duration = 0.05
        animation.repeatCount = 5
        animation.autoreverses = true
        animation.fromValue = NSValue(cgPoint: CGPoint(x: center.x - 5, y: center.y))
        animation.toValue = NSValue(cgPoint: CGPoint(x: center.x + 5, y: center.y))
        layer.add(animation, forKey: "position")
    }
}

extension UIButton {
    func animateTap() {
        let scaleAnimation = CAKeyframeAnimation(keyPath: "transform.scale")
        scaleAnimation.values = [1, 0.9, 1]
        scaleAnimation.keyTimes = [0, 0.2, 1]

        let opacityAnimation = CAKeyframeAnimation(keyPath: "opacity")
        opacityAnimation.values = [0.4, 0.8, 1]
        opacityAnimation.keyTimes = [0, 0.2, 1]

        let animationGroup = CAAnimationGroup()
        animationGroup.duration = 1.5
        animationGroup.animations = [scaleAnimation, opacityAnimation]
        layer.add(animationGroup, forKey: "groupAnimation")
    }
}
