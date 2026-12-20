import AppKit
import ServiceManagement
import SwiftUI

struct BoardItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var isDone = false
}

enum Section: String, Codable, CaseIterable {
    case goals = "Goals"
    case purchases = "To buy"

    var symbol: String {
        switch self {
        case .goals: return "target"
        case .purchases: return "bag"
        }
    }

    var placeholder: String {
        switch self {
        case .goals: return "Add a goal…"
        case .purchases: return "Add something to buy…"
        }
    }
}

struct Board: Codable {
    var year: Int
    var goals: [BoardItem] = []
    var purchases: [BoardItem] = []
}

@MainActor
final class BoardStore: ObservableObject {
    @Published var board: Board {
        didSet { save() }
    }

    private static let fileURL: URL = {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VisionBoard", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("board.json")
    }()

    init() {
        if let saved = try? Data(contentsOf: Self.fileURL),
           let decoded = try? JSONDecoder().decode(Board.self, from: saved) {
            board = decoded
            return
        }
        let nextYear = Calendar.current.component(.year, from: Date()) + 1
        board = Board(year: nextYear)
    }

    func items(in section: Section) -> [BoardItem] {
        switch section {
        case .goals: return board.goals
        case .purchases: return board.purchases
        }
    }

    func binding(for section: Section) -> Binding<[BoardItem]> {
        switch section {
        case .goals: return Binding(get: { self.board.goals }, set: { self.board.goals = $0 })
        case .purchases: return Binding(get: { self.board.purchases }, set: { self.board.purchases = $0 })
        }
    }

    func add(_ title: String, to section: Section) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        binding(for: section).wrappedValue.append(BoardItem(title: trimmed))
    }

    func remove(_ item: BoardItem, from section: Section) {
        binding(for: section).wrappedValue.removeAll { $0.id == item.id }
    }

    var progress: (done: Int, total: Int) {
        let all = board.goals + board.purchases
        return (all.filter(\.isDone).count, all.count)
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let encoded = try? encoder.encode(board) else { return }
        try? encoded.write(to: Self.fileURL, options: .atomic)
    }
}

struct ItemRow: View {
    @Binding var item: BoardItem
    let onDelete: () -> Void
    @State private var isHovering = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.15)) { item.isDone.toggle() }
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(item.isDone ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)

            TextField("", text: $item.title, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .strikethrough(item.isDone)
                .foregroundStyle(item.isDone ? .secondary : .primary)

            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .opacity(isHovering ? 1 : 0)
            .help("Delete")
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
    }
}

struct SectionView: View {
    let section: Section
    @ObservedObject var store: BoardStore
    @State private var draft = ""

    var body: some View {
        let items = store.items(in: section)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(section.rawValue, systemImage: section.symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(items.filter(\.isDone).count)/\(items.count)")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }

            ForEach(store.binding(for: section)) { $item in
                ItemRow(item: $item) { store.remove(item, from: section) }
            }

            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 15)
                TextField(section.placeholder, text: $draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .onSubmit {
                        store.add(draft, to: section)
                        draft = ""
                    }
            }
            .padding(.vertical, 3)
        }
    }
}

struct BoardView: View {
    @ObservedObject var store: BoardStore
    @AppStorage("isPinned") private var isPinned = true
    let onPinChange: (Bool) -> Void

    var body: some View {
        let progress = store.progress
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text("Vision \(String(store.board.year))")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Spacer()
                Button {
                    isPinned.toggle()
                    onPinChange(isPinned)
                } label: {
                    Image(systemName: isPinned ? "pin.fill" : "pin.slash")
                        .foregroundStyle(isPinned ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
                .help(isPinned ? "Pinned above other windows" : "Not pinned")
            }

            ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                .tint(.green)
            Text("\(progress.done) of \(progress.total) done")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Section.allCases, id: \.self) { section in
                        SectionView(section: section, store: store)
                    }
                }
                .padding(.bottom, 8)
            }
            .scrollIndicators(.never)
        }
        .padding(.horizontal, 16)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .frame(minWidth: 260, minHeight: 300)
        .background(VisualEffectBackground().ignoresSafeArea())
    }
}

struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

final class BoardWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: BoardWindow?
    private var statusItem: NSStatusItem?
    private let store = BoardStore()

    func applicationDidFinishLaunching(_ notification: Notification) {
        installEditMenu()
        createWindow()
        createStatusItem()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    private var isPinned: Bool {
        UserDefaults.standard.object(forKey: "isPinned") as? Bool ?? true
    }

    private func createWindow() {
        let window = BoardWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 460),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.contentView = NSHostingView(rootView: BoardView(store: store) { [weak self] pinned in
            self?.applyPin(pinned)
        })
        if !window.setFrameUsingName("VisionBoardWindow"), let screen = NSScreen.main {
            let visible = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: visible.maxX - 320, y: visible.maxY - 480))
        }
        window.setFrameAutosaveName("VisionBoardWindow")
        self.window = window
        applyPin(isPinned)
        window.makeKeyAndOrderFront(nil)
    }

    private func applyPin(_ pinned: Bool) {
        window?.level = pinned ? .floating : .normal
        statusItem?.menu = buildMenu()
    }

    private func createStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "target", accessibilityDescription: "Vision Board")
        statusItem = item
        item.menu = buildMenu()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Show Vision Board", action: #selector(showWindow), keyEquivalent: "").target = self

        let pinItem = NSMenuItem(title: "Keep on top", action: #selector(togglePin), keyEquivalent: "")
        pinItem.target = self
        pinItem.state = isPinned ? .on : .off
        menu.addItem(pinItem)

        let loginItem = NSMenuItem(title: "Open at login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    @objc private func showWindow() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func togglePin() {
        let pinned = !isPinned
        UserDefaults.standard.set(pinned, forKey: "isPinned")
        applyPin(pinned)
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not change the login setting"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
        statusItem?.menu = buildMenu()
    }

    private func installEditMenu() {
        let mainMenu = NSMenu()
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)
        NSApp.mainMenu = mainMenu
    }
}

@main
struct VisionBoardMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
