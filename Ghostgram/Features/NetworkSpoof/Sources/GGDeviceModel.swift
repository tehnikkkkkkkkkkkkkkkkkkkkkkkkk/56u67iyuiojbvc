import Foundation
import TelegramCore
import PromptUI
import GGCore
import GGHooks
import GGSettingsUI

// «Приватность › Подмены › Устройство в списке сеансов»: the device model Telegram is told in
// `initConnection` (Settings › Devices shows it). Per account; applies the next time the network
// starts (`GGNetworkHooks.initConnection`). Nothing changes on the phone itself.

enum GGDeviceModel {
    static let section = GGMenuSectionID("privacy.spoofing.device")

    private static let presets: [(value: String, name: String)] = [
        ("xiaomi", "Xiaomi 14"),
        ("samsung", "Samsung Galaxy S24"),
        ("pixel", "Google Pixel 8 Pro"),
        ("macbook", "MacBook Pro")
    ]

    /// nil = the real device.
    static func name(account: GGAccountID) -> String? {
        let preset = GGNetworkSpoofSettings.deviceModelPreset.value(for: account)
        if preset == "custom" {
            let custom = GGNetworkSpoofSettings.deviceModelCustom.value(for: account).trimmingCharacters(in: .whitespacesAndNewlines)
            return custom.isEmpty ? nil : custom
        }
        return GGDeviceModel.presets.first(where: { $0.value == preset })?.name
    }

    /// Main thread, before `GGHookRegistry.freeze()`.
    static func register() {
        GGNetworkHooks.initConnection.register({ parameters, context in
            if let name = GGDeviceModel.name(account: context.accountId.gg) {
                parameters.deviceModel = name
            }
        })
        GGDeviceModel.registerMenu()
    }

    private static func registerMenu() {
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(
            id: GGDeviceModel.section,
            screen: .tab(.privacySpoofing),
            order: 500,
            header: { GGStrings.NetworkSpoof.Device.header },
            footer: { _ in GGStrings.NetworkSpoof.Device.footer }
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "networkSpoof.deviceModelPreset",
            section: GGDeviceModel.section,
            order: 100,
            title: { GGStrings.NetworkSpoof.Device.model },
            icon: .bundle("Chat/Context Menu/Devices"),
            kind: .choice(.account(GGNetworkSpoofSettings.deviceModelPreset), options: [
                GGMenuChoiceOption(value: "off", title: { GGStrings.NetworkSpoof.Device.off }),
                GGMenuChoiceOption(value: "xiaomi", title: { GGStrings.NetworkSpoof.Device.xiaomi }),
                GGMenuChoiceOption(value: "samsung", title: { GGStrings.NetworkSpoof.Device.samsung }),
                GGMenuChoiceOption(value: "pixel", title: { GGStrings.NetworkSpoof.Device.pixel }),
                GGMenuChoiceOption(value: "macbook", title: { GGStrings.NetworkSpoof.Device.macbook }),
                GGMenuChoiceOption(value: "custom", title: { GGStrings.NetworkSpoof.Device.custom })
            ]),
            searchKeywords: { [GGStrings.NetworkSpoof.Device.keywords] }
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "networkSpoof.deviceModelCustom",
            section: GGDeviceModel.section,
            order: 200,
            title: { GGStrings.NetworkSpoof.Device.customTitle },
            icon: nil,
            kind: .action({ context in
                let current = GGNetworkSpoofSettings.deviceModelCustom.value(for: context.accountID)
                context.present(promptController(context: context.context, text: GGStrings.NetworkSpoof.Device.customTitle, subtitle: GGStrings.NetworkSpoof.Device.customPrompt, value: current.isEmpty ? nil : current, placeholder: GGStrings.NetworkSpoof.Device.customPlaceholder, characterLimit: 64, apply: { value in
                    guard let value else {
                        return
                    }
                    GGNetworkSpoofSettings.deviceModelCustom.set(value.trimmingCharacters(in: .whitespacesAndNewlines), for: context.accountID)
                }))
            }),
            isVisible: { context in GGNetworkSpoofSettings.deviceModelPreset.value(for: context.accountID) == "custom" },
            searchKeywords: { [GGStrings.NetworkSpoof.Device.keywords] },
            label: { context in
                let name = GGNetworkSpoofSettings.deviceModelCustom.value(for: context.accountID)
                return name.isEmpty ? nil : name
            }
        ))
    }
}
