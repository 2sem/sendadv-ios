import XCTest
@testable import App

final class SendBatchSessionTests: XCTestCase {
	private let originalRecipients = (1...41).map { "original-\($0)" }

	func test_dismissingSecondConfirmationStopsOldBatchesAndPreservesPartialHistory() {
		var session = SendBatchSession(recipients: originalRecipients, resendBody: "Old body", resendSkippedCount: 2)
		session.confirm(messageBody: "Old body")
		XCTAssertEqual(session.confirmationDismissed(), .openComposer(messageBody: "Old body"))
		let sent = SendHistoryRules.updatedSentCount(
			current: 0, batchCount: session.recipients.count, totalCount: session.totalRecipientCount, outcome: .sent
		)
		XCTAssertTrue(session.advanceAfterSend())
		XCTAssertEqual(session.batchNumber, 2)

		// Both swipe and the Cancel button reach this transition without calling confirm.
		XCTAssertEqual(session.confirmationDismissed(), .cancelled)
		let sentAfterCancel = SendHistoryRules.updatedSentCount(
			current: sent, batchCount: 0, totalCount: session.totalRecipientCount, outcome: .cancelled
		)
		XCTAssertEqual(sentAfterCancel, 20)
		XCTAssertEqual(SendHistoryRules.status(sentCount: sentAfterCancel, totalCount: 41, outcome: .cancelled), .partial)
		XCTAssertTrue(session.recipients.isEmpty)
		XCTAssertFalse(session.advanceAfterSend())
		XCTAssertNil(session.confirmationDismissed())

		var fresh = SendBatchSession(recipients: ["new-recipient"])
		fresh.confirm(messageBody: nil)
		XCTAssertEqual(fresh.confirmationDismissed(), .openComposer(messageBody: nil))
		XCTAssertEqual(fresh.recipients, ["new-recipient"])
		XCTAssertEqual(fresh.batchNumber, 1)
		XCTAssertEqual(fresh.totalRecipientCount, 1)
		XCTAssertNil(fresh.resendBody)
		XCTAssertEqual(fresh.resendSkippedCount, 0)
		XCTAssertFalse(fresh.advanceAfterSend())
	}

	func test_confirmingEachBatchOpensOnlyThatBatchAndCompletesInOrder() {
		var session = SendBatchSession(recipients: originalRecipients)
		for batch in [Array(originalRecipients[0..<20]), Array(originalRecipients[20..<40]), [originalRecipients[40]]] {
			XCTAssertEqual(session.batchCount, 3)
			session.confirm(messageBody: nil)
			XCTAssertEqual(session.confirmationDismissed(), .openComposer(messageBody: nil))
			XCTAssertEqual(session.recipients, batch)
			XCTAssertNil(session.confirmationDismissed())
			XCTAssertEqual(session.advanceAfterSend(), batch.count == 20)
		}
		XCTAssertTrue(session.recipients.isEmpty)
	}
}
