import UIKit

class AlertView: UIView {
    private let label = UILabel()

    var alertText = "" {
        didSet { label.text = alertText }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        backgroundColor = .red
        label.textColor = .white
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 20)
        addSubview(label)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
    }
}
