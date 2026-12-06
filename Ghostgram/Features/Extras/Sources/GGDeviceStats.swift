import Foundation
import UIKit
import Darwin
import SwiftSignalKit
import GGCore
import GGHooks
import GGSettingsUI

// More › Ghostgram Settings › Device stats: a small counter in the corner of the screen with the
// app's FPS, memory, CPU load and the device's thermal state. iOS has no public API for a
// temperature in degrees, so the thermal state (nominal / fair / serious / critical) is shown.
// Off by default; the counter only runs while it is on and the app is in the foreground.

enum GGDeviceStats {
    static let enabled = GGSetting<Bool>("extras.deviceStats.enabled", default: false)
    static let showFps = GGSetting<Bool>("extras.deviceStats.fps", default: true)
    static let showMemory = GGSetting<Bool>("extras.deviceStats.memory", default: true)
    static let showCpu = GGSetting<Bool>("extras.deviceStats.cpu", default: true)
    static let showThermal = GGSetting<Bool>("extras.deviceStats.thermal", default: true)

    static let section = GGMenuSectionID("more.ghostgramSettings.deviceStats")

    private static var overlay: GGDeviceStatsOverlay?
    private static var settingDisposable: Disposable?
    private static var isActive = true

    static func declare() {
        let _ = GGDeviceStats.enabled
        let _ = GGDeviceStats.showFps
        let _ = GGDeviceStats.showMemory
        let _ = GGDeviceStats.showCpu
        let _ = GGDeviceStats.showThermal
    }

    /// Main thread, before `GGHookRegistry.freeze()`.
    static func register() {
        GGLifecycleHooks.applicationDidBecomeActive.register({
            GGDeviceStats.isActive = true
            GGDeviceStats.refresh()
        })
        GGLifecycleHooks.applicationWillResignActive.register({
            GGDeviceStats.isActive = false
            GGDeviceStats.refresh()
        })
        GGDeviceStats.settingDisposable = (GGDeviceStats.enabled.signal
        |> distinctUntilChanged).start(next: { _ in
            Queue.mainQueue().async {
                GGDeviceStats.refresh()
            }
        })
        GGDeviceStats.registerMenu()
    }

    private static func refresh() {
        if GGDeviceStats.enabled.value && GGDeviceStats.isActive {
            if GGDeviceStats.overlay == nil {
                GGDeviceStats.overlay = GGDeviceStatsOverlay()
            }
            GGDeviceStats.overlay?.start()
        } else {
            GGDeviceStats.overlay?.stop()
            if !GGDeviceStats.enabled.value {
                GGDeviceStats.overlay = nil
            }
        }
    }

    private static func registerMenu() {
        GGMenuRegistry.register(section: GGMenuSectionDescriptor(
            id: GGDeviceStats.section,
            screen: .tab(.moreGhostgramSettings),
            order: 250,
            header: { GGStrings.Extras.Stats.header },
            footer: { _ in GGStrings.Extras.Stats.footer }
        ))
        GGMenuRegistry.register(GGMenuRow(
            id: "extras.deviceStats.enabled",
            section: GGDeviceStats.section,
            order: 100,
            title: { GGStrings.Extras.Stats.enabled },
            subtitle: { GGStrings.Extras.Stats.enabledInfo },
            icon: nil,
            kind: .toggle(.global(GGDeviceStats.enabled)),
            searchKeywords: { [GGStrings.Extras.Stats.keywords] }
        ))
        let items: [(String, Int, () -> String, GGSetting<Bool>)] = [
            ("extras.deviceStats.fps", 200, { GGStrings.Extras.Stats.fps }, GGDeviceStats.showFps),
            ("extras.deviceStats.memory", 300, { GGStrings.Extras.Stats.memory }, GGDeviceStats.showMemory),
            ("extras.deviceStats.cpu", 400, { GGStrings.Extras.Stats.cpu }, GGDeviceStats.showCpu),
            ("extras.deviceStats.thermal", 500, { GGStrings.Extras.Stats.thermal }, GGDeviceStats.showThermal)
        ]
        for (id, order, title, setting) in items {
            GGMenuRegistry.register(GGMenuRow(
                id: id,
                section: GGDeviceStats.section,
                order: order,
                title: title,
                icon: nil,
                kind: .toggle(.global(setting)),
                isVisible: { _ in GGDeviceStats.enabled.value },
                searchKeywords: { [GGStrings.Extras.Stats.keywords] }
            ))
        }
    }
}

/// A window above the app that lets every touch through and draws one line of text.
private final class GGDeviceStatsOverlay: NSObject {
    private var window: UIWindow?
    private let label = UILabel()
    private var displayLink: CADisplayLink?
    private var frames = 0
    private var lastTick: CFTimeInterval = 0
    private var fps = 0

    override init() {
        super.init()
    }

    func start() {
        if self.window == nil {
            let window = GGPassthroughWindow(frame: UIScreen.main.bounds)
            window.windowLevel = UIWindow.Level.statusBar + 100.0
            window.backgroundColor = .clear
            window.isUserInteractionEnabled = false
            let controller = UIViewController()
            controller.view.backgroundColor = .clear
            controller.view.isUserInteractionEnabled = false
            window.rootViewController = controller

            self.label.font = UIFont.monospacedSystemFont(ofSize: 10.0, weight: .semibold)
            self.label.textColor = .white
            self.label.numberOfLines = 0
            self.label.backgroundColor = UIColor(white: 0.0, alpha: 0.55)
            self.label.layer.cornerRadius = 6.0
            self.label.layer.masksToBounds = true
            controller.view.addSubview(self.label)
            self.window = window
        }
        self.window?.isHidden = false
        if self.displayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(self.tick(_:)))
            link.add(to: .main, forMode: .common)
            self.displayLink = link
            self.lastTick = 0
            self.frames = 0
        }
    }

    func stop() {
        self.displayLink?.invalidate()
        self.displayLink = nil
        self.window?.isHidden = true
    }

    @objc private func tick(_ link: CADisplayLink) {
        if self.lastTick == 0 {
            self.lastTick = link.timestamp
            return
        }
        self.frames += 1
        let elapsed = link.timestamp - self.lastTick
        if elapsed >= 1.0 {
            self.fps = Int((Double(self.frames) / elapsed).rounded())
            self.frames = 0
            self.lastTick = link.timestamp
            self.updateText()
        }
    }

    private func updateText() {
        var parts: [String] = []
        if GGDeviceStats.showFps.value {
            parts.append("FPS \(self.fps)")
        }
        if GGDeviceStats.showMemory.value, let memory = ggFootprintMegabytes() {
            parts.append("RAM \(Int(memory.rounded())) MB")
        }
        if GGDeviceStats.showCpu.value {
            parts.append("CPU \(Int(ggProcessCpuPercent().rounded()))%")
        }
        if GGDeviceStats.showThermal.value {
            parts.append(ggThermalText())
        }
        self.label.text = " " + parts.joined(separator: "  ") + " "
        self.label.sizeToFit()
        let top = (self.window?.safeAreaInsets.top ?? 20.0) + 2.0
        self.label.frame = CGRect(origin: CGPoint(x: 6.0, y: top), size: CGSize(width: self.label.bounds.width, height: self.label.bounds.height + 4.0))
    }
}

private final class GGPassthroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        return nil
    }
}

/// The app's footprint, the number Xcode's memory gauge shows.
private func ggFootprintMegabytes() -> Double? {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
        }
    }
    if result != KERN_SUCCESS {
        return nil
    }
    return Double(info.phys_footprint) / 1_048_576.0
}

/// The sum over the app's threads; can pass 100 on several cores.
private func ggProcessCpuPercent() -> Double {
    var list: thread_act_array_t?
    var count = mach_msg_type_number_t(0)
    guard task_threads(mach_task_self_, &list, &count) == KERN_SUCCESS, let threads = list else {
        return 0.0
    }
    var total = 0.0
    for index in 0 ..< Int(count) {
        var info = thread_basic_info()
        var infoCount = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(infoCount)) { rebound in
                thread_info(threads[index], thread_flavor_t(THREAD_BASIC_INFO), rebound, &infoCount)
            }
        }
        if result == KERN_SUCCESS && (info.flags & TH_FLAGS_IDLE) == 0 {
            total += Double(info.cpu_usage) / Double(TH_USAGE_SCALE) * 100.0
        }
    }
    vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: threads)), vm_size_t(Int(count) * MemoryLayout<thread_t>.stride))
    return total
}

private func ggThermalText() -> String {
    let state: String
    switch ProcessInfo.processInfo.thermalState {
    case .nominal:
        state = GGStrings.Extras.Stats.thermalNominal
    case .fair:
        state = GGStrings.Extras.Stats.thermalFair
    case .serious:
        state = GGStrings.Extras.Stats.thermalSerious
    case .critical:
        state = GGStrings.Extras.Stats.thermalCritical
    @unknown default:
        state = GGStrings.Extras.Stats.thermalNominal
    }
    return GGStrings.Extras.Stats.thermalLabel + " " + state
}
