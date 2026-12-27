import Foundation
import Testing
@testable import Use

struct LocalSetupAndRemainingTests {
    @Test func localInitialsAreBoundedAndOptional() {
        #expect(LocalSetupPreferences.normalizedInitials("  søfus ") == "SØ")
        #expect(LocalSetupPreferences.normalizedInitials("!👋") == "")
        #expect(LocalSetupPreferences.displayInitials("") == "U")
        #expect(LocalSetupPreferences.displayInitials("m a") == "MA")
    }

    @Test func guideIsResumableButNotForcedForExistingInventory() {
        #expect(LocalSetupPreferences.shouldOfferGuide(completed: false, hasItems: false))
        #expect(!LocalSetupPreferences.shouldOfferGuide(completed: true, hasItems: false))
        #expect(!LocalSetupPreferences.shouldOfferGuide(completed: false, hasItems: true))
    }

    @Test func remainingPercentageRespectsRangeAndLocale() {
        #expect(RemainingAmountInput.fraction(from: "0", decimalSeparator: ".") == Decimal.zero)
        #expect(RemainingAmountInput.fraction(from: "100", decimalSeparator: ".") == Decimal(1))
        #expect(RemainingAmountInput.fraction(from: "12,5", decimalSeparator: ",") == Decimal(string: "0.125"))
        #expect(RemainingAmountInput.fraction(from: "100.01", decimalSeparator: ".") == nil)
        #expect(RemainingAmountInput.fraction(from: "-1", decimalSeparator: ".") == nil)
        #expect(RemainingAmountInput.fraction(from: "2 apples", decimalSeparator: ".") == nil)
        #expect(RemainingAmountInput.fraction(from: "1.2.3", decimalSeparator: ".") == nil)
        #expect(RemainingAmountInput.fraction(from: "", decimalSeparator: ".") == nil)
        #expect(RemainingAmountInput.percentText(for: Decimal(string: "0.125")!, decimalSeparator: ",") == "12,5")
    }
}
