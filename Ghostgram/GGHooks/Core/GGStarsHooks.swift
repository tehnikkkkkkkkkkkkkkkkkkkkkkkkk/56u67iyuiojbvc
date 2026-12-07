// Compiled into TelegramCore (filegroup //Ghostgram/GGHooks:TelegramCoreHookSources).
// The account's Stars and TON balances as features show them («Локальные звёзды», «Локальный TON»:
// a number shown on this device only; the server still checks the real balance).

import Foundation
import SwiftSignalKit
import GGCore

public enum GGStarsHooks {
    /// Policy: the Stars balance shown instead of the real one (first non-nil wins; nil = the real
    /// one). Asked on the main queue on every publish of a Stars balance (`StarsContext`) and on
    /// every read of its `currentState`: answer from memory.
    public static let displayedBalance = GGHookPoint<(StarsAmount) -> StarsAmount?>("stars.displayedBalance")

    /// Same for the TON balance (`StarsContext` with `ton == true`); the amount is in nano-TON
    /// (`value` is nano-TON: 1 TON = 1_000_000_000). First non-nil wins; nil = the real one.
    public static let displayedTonBalance = GGHookPoint<(StarsAmount) -> StarsAmount?>("stars.displayedTonBalance")

    /// Every live Stars balance publishes its state again through `displayedBalance` — call after
    /// the shown balance changed. Any thread.
    public static func invalidate() {
        ggStarsBalanceInvalidations.putNext(Void())
    }
}

private let ggStarsBalanceInvalidations = ValuePipe<Void>()

/// GHOST hook target: `StarsContextImpl` (publish) and `StarsContext.currentState` — the state as
/// features show it (Stars through `displayedBalance`, TON through `displayedTonBalance`).
func ggDisplayedStarsState(_ state: StarsContext.State, ton: Bool) -> StarsContext.State {
    let hook = ton ? GGStarsHooks.displayedTonBalance : GGStarsHooks.displayedBalance
    if hook.isEmpty {
        return state
    }
    for handler in hook.handlers {
        if let balance = handler(state.balance) {
            var state = state
            state.balance = balance
            return state
        }
    }
    return state
}

/// GHOST hook target: `StarsContextImpl.init`. `republish` runs on the main queue after
/// `GGStarsHooks.invalidate()`. Nil — nothing subscribed — for TON and while no feature changes
/// the shown balance.
///
/// TON stays unsubscribed here on purpose: `AccountContextImpl.init` builds a TON `StarsContext`
/// for every account at launch (`self.tonContext = engine.payments.peerTonContext()`), so this
/// would be the first-ever call of this path for `ton == true` on every cold start. A TON balance
/// still shows the fake amount — `ggDisplayedStarsState` applies `displayedTonBalance` whenever the
/// state is read or re-published — it just will not force an immediate refresh of an open TON
/// screen the moment the setting changes; next read of the balance already shows it.
func ggObserveStarsBalanceInvalidation(ton: Bool, _ republish: @escaping () -> Void) -> Disposable? {
    if ton || GGStarsHooks.displayedBalance.isEmpty {
        return nil
    }
    return ggStarsBalanceInvalidations.signal().start(next: { _ in
        Queue.mainQueue().async {
            republish()
        }
    })
}
