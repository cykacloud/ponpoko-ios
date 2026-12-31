import Design
import Kit
import Rounds
import SwiftUI
import Texts
import Vault

/// The menu bar of an iPad, and the same keys without it.
struct Menus: Commands {
    @FocusedValue(\.helm) private var focused
    @State private var front = Front.shared
    private var helm: Helm? { focused ?? front.helm }
    @Environment(\.openWindow) private var openWindow
    @Bindable var work: Workspace

    var body: some Commands {
        CommandGroup(replacing: .appSettings) { Button(T.settingsTitle + "…") { helm?.show(.settings) }.keyboardShortcut(",").disabled(helm == nil) }
        CommandGroup(replacing: .newItem) {
            Button(T.widgetsNew) { helm?.writesIssue = true }.keyboardShortcut("n").disabled(helm?.session.canWrite != true)
            Button(T.menuWindow) { openWindow(id: Door.window) }.keyboardShortcut("n", modifiers: [.command, .shift])
        }
        CommandGroup(after: .toolbar) {
            Picker(T.settingsTheme, selection: $work.preferences.look) {
                Text(T.settingsAutomatic).tag(Preferences.Look.system)
                Text(T.settingsLight).tag(Preferences.Look.light)
                Text(T.settingsDark).tag(Preferences.Look.dark)
            }
        }
        CommandMenu(T.menuGo) {
            Button(T.menuPalette) { withAnimation(.snappy(duration: 0.2)) { helm?.seeks.toggle() } }.keyboardShortcut("k").disabled(helm == nil)
            Button(T.menuSearch) { helm?.tab = .search }.keyboardShortcut("f", modifiers: [.command, .shift]).disabled(helm == nil)
            Button(T.menuBack) { helm?.router.back() }.keyboardShortcut("[").disabled(helm?.canGoBack != true)
            if let helm {
                Divider()
                ForEach(Array(helm.tabs.enumerated()), id: \.element) { i, spot in
                    let button = Button(helm.title(spot), systemImage: (spot.place?.icon ?? .filter).symbol) { helm.tab = .spot(spot) }
                    if i < 9 { button.keyboardShortcut(KeyEquivalent(Character(String(i + 1)))) } else { button }
                }
                if !helm.session.visits.isEmpty {
                    Divider()
                    Menu(T.menuRecent) { ForEach(helm.session.visits.prefix(12)) { v in Button(v.title, systemImage: v.place.icon.symbol) { helm.router.open(v.place) } } }
                }
            }
        }
        CommandMenu(T.menuPage) {
            let page = helm?.page
            Button(T.menuRefresh) { helm?.refresh() }.keyboardShortcut("r").disabled(helm == nil)
            Divider()
            Button(T.commonCopyLink) { UIPasteboard.general.url = page; work.notice = Notice(T.commonCopied, .check, .good) }.keyboardShortcut("c", modifiers: [.command, .shift]).disabled(page == nil)
            Button(T.commonBrowser) { if let page { UIApplication.shared.open(page) } }.keyboardShortcut("o", modifiers: [.command, .shift]).disabled(page == nil)
            Button(T.menuPageWindow) { if let page, let helm { helm.openWindow?(.page(page, account: helm.session.id)) } }.keyboardShortcut("o", modifiers: [.command, .option]).disabled(page == nil || helm?.openWindow == nil)
        }
        CommandGroup(replacing: .help) { if let home = URL(string: "https://github.com/cykacloud/ponpoko-ios") { Link(T.menuHelp, destination: home) } }
    }
}
