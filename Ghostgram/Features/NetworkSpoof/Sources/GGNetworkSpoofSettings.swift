import Foundation
import GGCore

// Settings of «Приватность › Подмены»: the number and the profile substitutions, both per account
// and on this device only. Toggles default to off.

public enum GGNetworkSpoofSettings {
    // MARK: Phone number (this device only)
    public static let fakePhoneEnabled = GGAccountSetting<Bool>("networkSpoof.fakePhoneEnabled", default: false)
    /// Digits only, up to 15.
    public static let fakePhone = GGAccountSetting<String>("networkSpoof.fakePhone", default: "")

    // MARK: Profile substitution (this device only)
    public static let profileRedirectEnabled = GGAccountSetting<Bool>("networkSpoof.profileRedirectEnabled", default: false)
    /// Source peer (`GGPeerKey.stringValue`) → the peer whose profile opens instead.
    public static let profileRedirects = GGAccountSetting<[String: GGPeerKey]>("networkSpoof.profileRedirects", default: [:])

    // MARK: Username and star level of your own profile (this device only, display only)
    public static let fakeUsernameEnabled = GGAccountSetting<Bool>("networkSpoof.fakeUsernameEnabled", default: false)
    /// Without «@».
    public static let fakeUsername = GGAccountSetting<String>("networkSpoof.fakeUsername", default: "")
    public static let fakeRatingEnabled = GGAccountSetting<Bool>("networkSpoof.fakeRatingEnabled", default: false)
    public static let fakeRatingLevel = GGAccountSetting<Int64>("networkSpoof.fakeRatingLevel", default: 1)

    // MARK: Device model in the session list (per account; applies when the network restarts)
    /// "off", "xiaomi", "samsung", "pixel", "macbook" or "custom".
    public static let deviceModelPreset = GGAccountSetting<String>("networkSpoof.deviceModelPreset", default: "off")
    public static let deviceModelCustom = GGAccountSetting<String>("networkSpoof.deviceModelCustom", default: "")

    static func declare() {
        let _ = GGNetworkSpoofSettings.deviceModelPreset
        let _ = GGNetworkSpoofSettings.deviceModelCustom
        let _ = GGNetworkSpoofSettings.fakeUsernameEnabled
        let _ = GGNetworkSpoofSettings.fakeUsername
        let _ = GGNetworkSpoofSettings.fakeRatingEnabled
        let _ = GGNetworkSpoofSettings.fakeRatingLevel
        let _ = GGNetworkSpoofSettings.fakePhoneEnabled
        let _ = GGNetworkSpoofSettings.fakePhone
        let _ = GGNetworkSpoofSettings.profileRedirectEnabled
        let _ = GGNetworkSpoofSettings.profileRedirects
    }
}
