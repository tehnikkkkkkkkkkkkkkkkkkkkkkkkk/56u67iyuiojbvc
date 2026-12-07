import Foundation
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import PromptUI
import GGCore
import GGSettingsUI

// More › Fake gifts › TON: «Локальный TON» — the TON balance this device shows instead of the real
// one (`GGStarsHooks.displayedTonBalance` in TelegramCore). Only the number on screen changes:
// withdrawals and payments are still checked by the server against the real balance.

enum GGLocalTon {
    private static let nanoPerTon: Int64 = 1_000_000_000

    /// Nano-TON; nil = the real balance.
    static let balance = GGSetting<Int64?>("fakeGifts.localTon", default: nil)

    static let section = GGMenuSectionID("more.fakeGifts.ton")

    private static var settingDisposable: Disposable?

    static func declare() {
        let _ = GGLocalTon.balance
    }

    /// Main thread, before `GGHookRegistry.freeze()`.
    static func register() {
        GGStarsHooks.displayedTonBalance.register({ _ in
            // `StarsAmount.value` is whole units, `.nanos` the 0...999_999_999 fraction (same split
            // Telegram's own formatters assume, down to `Int32(starsAmount.value)` with no bounds
            // check) — never the raw nano-TON count, which overflows that cast past ~2.1 whole TON.
            return GGLocalTon.balance.value.map { nanoTon in
                let whole = nanoTon / GGLocalTon.nanoPerTon
                let fraction = Int32(nanoTon % GGLocalTon.nanoPerTon)
                return StarsAmount(value: whole, nanos: fraction)
            }
        })
        GGLocalTon.settingDisposable = (GGLocalTon.balance.signal
        |> distinctUntilChanged).start(next: { _ in
            GGStarsHooks.invalidate()
        })
        GGLocalTon.registerMenu()
    }

    private static func registerMenu() {
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(
            id: GGLocalTon.section,
            screen: .tab(.moreFakeGifts),
            order: 310,
            header: { GGStrings.FakeGifts.Ton.header },
            footer: { _ in GGStrings.FakeGifts.Ton.footer }
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "fakeGifts.localTon",
            section: GGLocalTon.section,
            order: 100,
            title: { GGStrings.FakeGifts.Ton.title },
            subtitle: { GGStrings.FakeGifts.Ton.info },
            icon: .bundle("Chat/Context Menu/Stars"),
            kind: .action({ context in
                GGLocalTon.edit(menuContext: context)
            }),
            searchKeywords: { [GGStrings.FakeGifts.Ton.keywords] },
            label: { context in
                guard let value = GGLocalTon.balance.value else {
                    return nil
                }
                return GGLocalTon.formatted(value, groupingSeparator: context.presentationData.dateTimeFormat.groupingSeparator)
            }
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "fakeGifts.localTon.reset",
            section: GGLocalTon.section,
            order: 200,
            title: { GGStrings.FakeGifts.Ton.reset },
            kind: .action({ _ in
                GGLocalTon.balance.set(nil)
            }),
            isVisible: { _ in GGLocalTon.balance.value != nil },
            isDestructive: true
        ))
    }

    private static func edit(menuContext: GGMenuContext) {
        let current = GGLocalTon.balance.value.map { GGLocalTon.formatted($0, groupingSeparator: "") }
        menuContext.present(promptController(context: menuContext.context, text: GGStrings.FakeGifts.Ton.title, subtitle: GGStrings.FakeGifts.Ton.promptText, value: current, placeholder: GGStrings.FakeGifts.Ton.placeholder, characterLimit: 32, apply: { value in
            guard let value else {
                return
            }
            GGLocalTon.balance.set(GGLocalTon.parse(value))
        }))
    }

    /// `text` as nano-TON: digits, then an optional `.` or `,` and up to 9 fraction digits. Nil when
    /// there are no digits (the real balance again); capped at `Int64.max`.
    static func parse(_ text: String) -> Int64? {
        var integer: Int64?
        var fraction = ""
        var inFraction = false
        for scalar in text.unicodeScalars {
            if scalar == "." || scalar == "," {
                inFraction = true
                continue
            }
            guard scalar.value >= 48 && scalar.value <= 57 else {
                continue
            }
            if inFraction {
                if fraction.count < 9 {
                    fraction.unicodeScalars.append(scalar)
                }
            } else {
                let digit = Int64(scalar.value - 48)
                let value = integer ?? 0
                if value > (Int64.max / GGLocalTon.nanoPerTon - digit) / 10 {
                    return Int64.max
                }
                integer = value * 10 + digit
            }
        }
        if integer == nil && fraction.isEmpty {
            return nil
        }
        let padded = fraction + String(repeating: "0", count: 9 - fraction.count)
        let nanos = Int64(padded) ?? 0
        return (integer ?? 0) * GGLocalTon.nanoPerTon + nanos
    }

    static func formatted(_ value: Int64, groupingSeparator: String) -> String {
        let whole = value / GGLocalTon.nanoPerTon
        let fraction = value % GGLocalTon.nanoPerTon
        let digits = String(whole)
        var result = ""
        for (index, character) in digits.enumerated() {
            if index > 0 && (digits.count - index) % 3 == 0 {
                result += groupingSeparator
            }
            result.append(character)
        }
        if fraction != 0 {
            var tail = String(fraction)
            tail = String(repeating: "0", count: 9 - tail.count) + tail
            while tail.hasSuffix("0") {
                tail.removeLast()
            }
            result += "." + tail
        }
        return result
    }
}
