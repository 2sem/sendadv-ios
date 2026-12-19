/// Owns the recipient snapshot and presentation phase for one send attempt.
struct SendBatchSession {
	static let batchSize = 20

	enum ConfirmationDismissal: Equatable {
		case cancelled
		case openComposer(messageBody: String?)
	}

	private enum Phase {
		case confirming
		case openingComposer(messageBody: String?)
		case composing
		case finished
	}

	private let allRecipients: [String]
	let resendBody: String?
	let resendSkippedCount: Int
	private var phase = Phase.confirming
	private(set) var batchNumber = 1

	init(recipients: [String], resendBody: String? = nil, resendSkippedCount: Int = 0) {
		self.allRecipients = recipients
		self.resendBody = resendBody
		self.resendSkippedCount = resendSkippedCount
	}

	var totalRecipientCount: Int { allRecipients.count }
	var batchCount: Int { (totalRecipientCount + Self.batchSize - 1) / Self.batchSize }

	var isComposing: Bool {
		if case .composing = phase { return true }
		return false
	}

	var recipients: [String] {
		if case .finished = phase { return [] }
		let start = (batchNumber - 1) * Self.batchSize
		return Array(allRecipients[start..<min(start + Self.batchSize, totalRecipientCount)])
	}

	mutating func confirm(messageBody: String?) {
		guard case .confirming = phase else { return }
		phase = .openingComposer(messageBody: messageBody)
	}

	mutating func confirmationDismissed() -> ConfirmationDismissal? {
		switch phase {
		case .confirming:
			phase = .finished
			return .cancelled
		case .openingComposer(let messageBody):
			phase = .composing
			return .openComposer(messageBody: messageBody)
		case .composing, .finished:
			return nil
		}
	}

	/// Advances only after a successful composer result and only while recipients remain.
	mutating func advanceAfterSend() -> Bool {
		guard isComposing else { return false }
		guard batchNumber < batchCount else {
			phase = .finished
			return false
		}
		batchNumber += 1
		phase = .confirming
		return true
	}
}
