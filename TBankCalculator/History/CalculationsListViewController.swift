import UIKit

class CalculationsListViewController: UIViewController {
    @IBOutlet weak var calculationLabel: UILabel!

    var result: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        calculationLabel.text = result
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: false)
    }
}
