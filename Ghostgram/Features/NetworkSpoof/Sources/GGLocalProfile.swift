import Foundation
import Postbox
import TelegramCore
import AccountContext
import PromptUI
import GGCore
import GGHooks
import GGSettingsUI

// «Приватность › Подмены › Твой профиль на этом устройстве»: a fake @username and a fake star level
// on your own profile and in Settings. Display only, on this device: other people see the real
// ones, and opening, copying or sharing a link keeps using the real username.

enum GGLocalProfile {
    static let section = GGMenuSectionID("privacy.spoofing.display")

    /// Main thread, before `GGHookRegistry.freeze()`.
    static func register() {
        GGPeerInfoHooks.displayedUsername.register({ context, peerId, _ in
            guard peerId == context.account.peerId else {
                return nil
            }
            let account = context.account.id.gg
            guard GGNetworkSpoofSettings.fakeUsernameEnabled.value(for: account) else {
                return nil
            }
            let name = GGNetworkSpoofSettings.fakeUsername.value(for: account)
            return name.isEmpty ? nil : name
        })

        GGPeerInfoHooks.displayedStarRating.register({ context, peerId in
            guard peerId == context.account.peerId else {
                return nil
            }
            let account = context.account.id.gg
            guard GGNetworkSpoofSettings.fakeRatingEnabled.value(for: account) else {
                return nil
            }
            let level = Int32(clamping: max(0, GGNetworkSpoofSettings.fakeRatingLevel.value(for: account)))
            return TelegramStarRating(level: level, currentLevelStars: 0, stars: 0, nextLevelStars: nil)
        })

        GGLocalProfile.registerMenu()
    }

    private static func registerMenu() {
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(
            id: GGLocalProfile.section,
            screen: .tab(.privacySpoofing),
            order: 400,
            header: { GGStrings.NetworkSpoof.Display.header },
            footer: { _ in GGStrings.NetworkSpoof.Display.footer }
        ))

        GGMenuRegistry.register(GGMenuRow(
            id: "networkSpoof.fakeUsernameEnabled",
            section: GGLocalProfile.section,
            order: 100,
            title: { GGStrings.NetworkSpoof.Display.usernameToggle },
            subtitle: { GGStrings.NetworkSpoof.Display.usernameInfo },
            icon: .bundle("Chat/Context Menu/User"),
            kind: .toggle(.account(GGNetworkSpoofSettings.fakeUsernameEnabled)),
            searchKeywords: { [GGStrings.NetworkSpoof.Display.keywords] }
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "networkSpoof.fakeUsername",
            section: GGLocalProfile.section,
            order: 200,
            title: { GGStrings.NetworkSpoof.Display.usernameTitle },
            icon: nil,
            kind: .action({ context in
                let current = GGNetworkSpoofSettings.fakeUsername.value(for: context.accountID)
                context.present(promptController(context: context.context, text: GGStrings.NetworkSpoof.Display.usernameTitle, subtitle: GGStrings.NetworkSpoof.Display.usernamePrompt, value: current.isEmpty ? nil : current, placeholder: GGStrings.NetworkSpoof.Display.usernamePlaceholder, characterLimit: 32, apply: { value in
                    guard let value else {
                        return
                    }
                    GGNetworkSpoofSettings.fakeUsername.set(GGLocalProfile.cleanUsername(value), for: context.accountID)
                }))
            }),
            searchKeywords: { [GGStrings.NetworkSpoof.Display.keywords] },
            label: { context in
                let name = GGNetworkSpoofSettings.fakeUsername.value(for: context.accountID)
                return name.isEmpty ? nil : "@" + name
            },
            isVisible: { context in GGNetworkSpoofSettings.fakeUsernameEnabled.value(for: context.accountID) }
        ))

        GGMenuRegistry.register(GGMenuRow(
            id: "networkSpoof.fakeRatingEnabled",
            section: GGLocalProfile.section,
            order: 300,
            title: { GGStrings.NetworkSpoof.Display.ratingToggle },
            subtitle: { GGStrings.NetworkSpoof.Display.ratingInfo },
            icon: .bundle("Chat/Context Menu/Stars"),
            kind: .toggle(.account(GGNetworkSpoofSettings.fakeRatingEnabled)),
            searchKeywords: { [GGStrings.NetworkSpoof.Display.keywords] }
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "networkSpoof.fakeRatingLevel",
            section: GGLocalProfile.section,
            order: 400,
            title: { GGStrings.NetworkSpoof.Display.ratingTitle },
            icon: nil,
            kind: .action({ context in
                let current = GGNetworkSpoofSettings.fakeRatingLevel.value(for: context.accountID)
                context.present(promptController(context: context.context, text: GGStrings.NetworkSpoof.Display.ratingTitle, subtitle: GGStrings.NetworkSpoof.Display.ratingPrompt, value: "\(current)", placeholder: GGStrings.NetworkSpoof.Display.ratingPlaceholder, characterLimit: 9, apply: { value in
                    guard let value, let level = Int64(value.filter { $0.isNumber }) else {
                        return
                    }
                    GGNetworkSpoofSettings.fakeRatingLevel.set(level, for: context.accountID)
                }))
            }),
            searchKeywords: { [GGStrings.NetworkSpoof.Display.keywords] },
            label: { context in
                return "\(GGNetworkSpoofSettings.fakeRatingLevel.value(for: context.accountID))"
            },
            isVisible: { context in GGNetworkSpoofSettings.fakeRatingEnabled.value(for: context.accountID) }
        ))
    }

    /// Letters, digits and underscores only, at most 32 characters; «@» and spaces are dropped.
    static func cleanUsername(_ text: String) -> String {
        let allowed = text.filter { $0.isLetter || $0.isNumber || $0 == "_" }
        return String(allowed.prefix(32))
    }
}
