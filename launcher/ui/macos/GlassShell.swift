// SPDX-License-Identifier: GPL-3.0-only
/*
 *  Prism Launcher - Minecraft Launcher
 *
 *  This program is free software: you can redistribute it and/or modify
 *  it under the terms of the GNU General Public License as published by
 *  the Free Software Foundation, version 3.
 *
 *  This program is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *  GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License
 *  along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import AppKit
import SwiftUI

// MARK: - Entry points used by GlassShell.mm

@_cdecl("PLMakeHomeShell")
public func makeHomeShell() -> AnyObject { MainActor.assumeIsolated { HomeShell() } }

@_cdecl("PLMakeSidebarShell")
public func makeSidebarShell() -> AnyObject { MainActor.assumeIsolated { SidebarShell() } }

// MARK: - Model

@MainActor @Observable
final class ShellModel {
    var accent = Color.accentColor
    var actions: [String: ActionState] = [:]

    @ObservationIgnored var trigger: (String) -> Void = { _ in }
    @ObservationIgnored var menu: (String) -> NSMenu? = { _ in nil }

    struct ActionState: Equatable {
        var title = ""
        var toolTip = ""
        var enabled = false
        var visible = true
        var checked = false
    }

    func state(_ id: String) -> ActionState { actions[id] ?? ActionState() }
}

@MainActor @Observable
final class HomeModel {
    var name = ""
    var icon: NSImage?
    var selected = false
    var running = false
    var details: [String] = []
    var accountName = ""
    var portrait: NSImage?
}

@MainActor @Observable
final class SidebarModel {
    var pages: [PLPage] = []
    var selection: Int?
}

// MARK: - Shapes

/// A pointy-top regular hexagon with rounded corners.
struct Hexagon: Shape {
    var cornerRadius: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.height / 2, rect.width / 3.0.squareRoot())
        let corners = (0..<6).map { index -> CGPoint in
            let angle = -CGFloat.pi / 2 + CGFloat(index) * .pi / 3
            return CGPoint(x: rect.midX + cos(angle) * radius, y: rect.midY + sin(angle) * radius)
        }
        var path = Path()
        path.move(to: CGPoint(x: (corners[5].x + corners[0].x) / 2, y: (corners[5].y + corners[0].y) / 2))
        for index in 0..<6 {
            path.addArc(tangent1End: corners[index], tangent2End: corners[(index + 1) % 6], radius: cornerRadius)
        }
        path.closeSubpath()
        return path
    }
}

/// The lower half of a hexagon, open at the top so that a head can stick out of it.
struct PortraitMask: Shape {
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let upper = CGRect(x: rect.minX - 20, y: rect.minY - 100, width: rect.width + 40, height: 100 + rect.height / 2)
        return Hexagon(cornerRadius: cornerRadius).path(in: rect).union(Path(upper))
    }
}

// MARK: - Menus

/// Gives a SwiftUI button an NSView to open an NSMenu from.
struct MenuAnchor: NSViewRepresentable {
    final class Reference {
        weak var view: NSView?

        @MainActor func popUp(_ menu: NSMenu?) {
            guard let menu, let view else { return }
            let bottom = view.isFlipped ? view.bounds.maxY + 6 : view.bounds.minY - 6
            // The menu blocks until it is closed, let the button finish handling its click first.
            nonisolated(unsafe) let target = menu
            RunLoop.main.perform { MainActor.assumeIsolated { _ = target.popUp(positioning: nil, at: NSPoint(x: view.bounds.minX, y: bottom), in: view) } }
        }
    }

    let reference: Reference

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        reference.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { reference.view = view }
}

// MARK: - Inspector

struct InspectorView: View {
    let shell: ShellModel
    let home: HomeModel

    var body: some View {
        VStack(spacing: 0) {
            instanceIcon
                .padding(.top, 59)

            Text(home.name)
                .font(.system(size: 22, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .multilineTextAlignment(.center)
                .foregroundStyle(home.selected ? AnyShapeStyle(Color(nsColor: .textColor)) : AnyShapeStyle(.secondary))
                .padding(.horizontal, 14)
                .padding(.top, 17)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { if home.selected { shell.trigger("rename") } }

            HStack(spacing: 0) {
                RoundButton(shell: shell, id: "more", available: home.selected, opensMenu: true) { Image(systemName: "ellipsis").font(.system(size: 14, weight: .bold)) }
                    .frame(width: 62)
                PlayButton(shell: shell, available: home.selected && !home.running)
                RoundButton(shell: shell, id: "kill", available: home.selected) {
                    Image(nsImage: PLImages.glyphNamed("kill", size: 20))
                }
                .foregroundStyle(home.running ? AnyShapeStyle.destructive : AnyShapeStyle(.primary))
                .frame(width: 62)
            }
            .padding(.top, 17)

            Grid(horizontalSpacing: 0, verticalSpacing: 16.5) {
                GridRow(alignment: .top) {
                    ActionButton(shell: shell, id: "edit", glyph: .theme("instance-settings"))
                    ActionButton(shell: shell, id: "folder", glyph: .symbol("folder"))
                    ActionButton(shell: shell, id: "export", glyph: .theme("export"), opensMenu: true)
                }
                GridRow(alignment: .top) {
                    ActionButton(shell: shell, id: "duplicate", glyph: .theme("copy"))
                    ActionButton(shell: shell, id: "shortcut", glyph: .symbol("arrowshape.turn.up.right"))
                    ActionButton(shell: shell, id: "delete", glyph: .symbol("trash"), destructive: true)
                }
            }
            .padding(.top, 38)

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 2) {
                ForEach(Array(home.details.enumerated()), id: \.offset) { index, line in
                    Text(line).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(index == 0 && home.selected ? AnyShapeStyle(Color(nsColor: .textColor)) : AnyShapeStyle(.secondary))
                }
            }
            .font(.system(size: 13))
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 20)
            .padding(.leading, 12)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
    }

    private var instanceIcon: some View {
        Button { shell.trigger("icon") } label: {
            Group {
                if let icon = home.icon {
                    Image(nsImage: icon).resizable().interpolation(.high).scaledToFit()
                } else {
                    Color.clear
                }
            }
            .frame(width: 80, height: 80)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!home.selected)
        .opacity(home.selected ? 1 : 0.35)
        .help(shell.state("icon").title)
        .accessibilityLabel(shell.state("icon").title)
    }
}

extension AnyShapeStyle {
    static var destructive: AnyShapeStyle { AnyShapeStyle(Color(red: 0.94, green: 0.42, blue: 0.48)) }
}

/// Draws just the label, for buttons whose label has interactive glass. The glass itself responds to presses.
struct GlassLabelStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

struct PlayButton: View {
    let shell: ShellModel
    let available: Bool
    private let anchor = MenuAnchor.Reference()

    var body: some View {
        let state = shell.state("launch")
        let enabled = state.enabled && available
        Button { shell.trigger("launch") } label: {
            Image(systemName: "play.fill")
                .font(.system(size: 20))
                .foregroundStyle(enabled ? AnyShapeStyle(.black.opacity(0.7)) : AnyShapeStyle(.tertiary))
                .frame(width: 63, height: 72)
                .contentShape(Hexagon(cornerRadius: 9))
                // The glass button style has no hexagonal border shape. This has to be inside of the button to receive presses.
                .glassEffect(enabled ? .regular.tint(shell.accent).interactive() : .regular, in: Hexagon(cornerRadius: 9))
        }
        .buttonStyle(GlassLabelStyle())
        .background(MenuAnchor(reference: anchor))
        .onSecondaryClick { anchor.popUp(shell.menu("launch")) }
        .disabled(!enabled)
        .help(state.toolTip)
        .accessibilityLabel(state.title)
    }
}

struct RoundButton<Label: View>: View {
    let shell: ShellModel
    let id: String
    let available: Bool
    var opensMenu = false
    @ViewBuilder let label: Label
    private let anchor = MenuAnchor.Reference()

    var body: some View {
        let state = shell.state(id)
        Button { opensMenu ? anchor.popUp(shell.menu(id)) : shell.trigger(id) } label: {
            label
                .frame(width: 16, height: 16)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.extraLarge)
        .background(MenuAnchor(reference: anchor))
        .disabled(!state.enabled || !available)
        .help(state.toolTip)
        .accessibilityLabel(state.title)
    }
}

struct ActionButton: View {
    enum Glyph {
        case symbol(String)
        case theme(String)
    }

    let shell: ShellModel
    let id: String
    let glyph: Glyph
    var opensMenu = false
    var destructive = false
    private let anchor = MenuAnchor.Reference()

    var body: some View {
        let state = shell.state(id)
        Button { opensMenu ? anchor.popUp(shell.menu(id)) : shell.trigger(id) } label: {
            VStack(spacing: 5) {
                image
                    .foregroundStyle(destructive ? AnyShapeStyle.destructive : AnyShapeStyle(shell.accent))
                    .frame(height: 24)
                Text(state.title)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 61.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(MenuAnchor(reference: anchor))
        .onSecondaryClick { anchor.popUp(shell.menu(id)) }
        .disabled(!state.enabled)
        .opacity(state.enabled ? 1 : 0.35)
        .help(state.toolTip)
    }

    @ViewBuilder private var image: some View {
        switch glyph {
        case .symbol(let name): Image(systemName: name).font(.system(size: 18, weight: .regular))
        case .theme(let name): Image(nsImage: PLImages.glyphNamed(name, size: 23))
        }
    }
}

/// SwiftUI has no secondary click gesture, and `contextMenu` can't show an existing NSMenu.
private struct SecondaryClick: NSViewRepresentable {
    let action: () -> Void

    final class ClickView: NSView {
        var action: () -> Void = {}

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent else { return nil }
            let secondary = event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
            return secondary ? super.hitTest(point) : nil
        }

        override func rightMouseDown(with event: NSEvent) { action() }
        override func mouseDown(with event: NSEvent) { action() }
    }

    func makeNSView(context: Context) -> ClickView { ClickView() }
    func updateNSView(_ view: ClickView, context: Context) { view.action = action }
}

extension View {
    fileprivate func onSecondaryClick(_ action: @escaping () -> Void) -> some View {
        overlay(SecondaryClick(action: action).accessibilityHidden(true))
    }
}

// MARK: - Account

struct AccountView: View {
    static let hexagon = CGSize(width: 69, height: 79.7)

    let shell: ShellModel
    let home: HomeModel
    private let anchor = MenuAnchor.Reference()

    var body: some View {
        Button { anchor.popUp(shell.menu("accounts")) } label: {
            // The portrait has to stay in between the two pieces of glass, which rules out a GlassEffectContainer.
            VStack(spacing: -12) {
                portrait
                HStack(spacing: 5) {
                    Text(home.accountName)
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: "chevron.compact.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8.5)
                .frame(height: 28)
                .frame(minWidth: 69, maxWidth: 190)
                .fixedSize(horizontal: true, vertical: false)
                .glassEffect(.regular.interactive(), in: Capsule())
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(GlassLabelStyle())
        .background(alignment: .top) { MenuAnchor(reference: anchor).frame(height: 1) }
        .help(shell.state("accounts").toolTip)
        .accessibilityLabel(home.accountName)
        .fixedSize()
    }

    private var portrait: some View {
        Color.clear
            .frame(width: Self.hexagon.width, height: Self.hexagon.height)
            .overlay(alignment: .bottom) {
                if let image = home.portrait {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: Self.hexagon.width)
                        .mask { PortraitMask(cornerRadius: 10).frame(width: Self.hexagon.width, height: Self.hexagon.height)
                            .frame(maxHeight: .infinity, alignment: .bottom) }
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(.secondary)
                        .frame(maxHeight: .infinity)
                }
            }
            .glassEffect(.regular.interactive(), in: Hexagon(cornerRadius: 10))
    }
}

// MARK: - Sidebar

struct SidebarView: View {
    let shell: ShellModel
    @Bindable var sidebar: SidebarModel
    let onSelect: (Int) -> Void

    var body: some View {
        List(selection: Binding(get: { sidebar.selection }, set: { if let row = $0, row != sidebar.selection { onSelect(row) } })) {
            ForEach(sidebar.pages, id: \.row) { page in
                Label {
                    Text(page.title)
                } icon: {
                    Image(nsImage: page.image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .foregroundStyle(shell.accent)
                }
                .tag(page.row)
            }
        }
        .listStyle(.sidebar)
    }
}

// MARK: - Views laid over the Qt content

/// Covers the whole Qt view, but only claims the events that belong to native views.
final class OverlayView: NSView {
    var claims: (NSView) -> Bool = { _ in true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point), hit !== self else { return nil }
        return claims(hit) ? hit : nil
    }
}

/// Never becomes first responder, so that keyboard focus stays with Qt.
final class PassiveHostingView<Content: View>: NSHostingView<Content> {
    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - Shells

@MainActor
class Shell: NSObject, NSToolbarDelegate, @MainActor NSToolbarItemValidation {
    let model = ShellModel()
    let overlay = OverlayView()
    let split = NSSplitViewController()
    let content = NSViewController()
    weak var window: NSWindow?

    @objc var onAction: ((String) -> Void)? {
        didSet { model.trigger = { [weak self] in self?.onAction?($0) } }
    }
    @objc var menuProvider: ((String) -> NSMenu?)? {
        didSet { model.menu = { [weak self] in self?.menuProvider?($0) } }
    }
    @objc var onPaneWidth: ((CGFloat) -> Void)?

    var pane: NSView { paneItem.viewController.view }
    var paneItem: NSSplitViewItem { fatalError("abstract") }
    var toolbarIdentifiers: [NSToolbarItem.Identifier] { [] }
    private var toolbarItems: [String: NSToolbarItem] = [:]
    private var lastWidth: CGFloat = -1

    @objc(attachToWindow:inView:)
    func attach(to window: NSWindow, in view: NSView) {
        self.window = window
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.toolbarStyle = .unified

        overlay.frame = view.bounds
        overlay.autoresizingMask = [.width, .height]
        split.view.frame = overlay.bounds
        split.view.autoresizingMask = [.width, .height]
        overlay.addSubview(split.view)
        overlay.claims = { [weak self] hit in
            guard let self else { return false }
            return hit !== self.split.splitView && !hit.isDescendant(of: self.content.view.superview ?? self.content.view)
                && String(describing: type(of: hit)) != "NSTitlebarBackgroundView"
        }
        view.addSubview(overlay)

        let toolbar = NSToolbar(identifier: "Refract.\(type(of: self))")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar

        NotificationCenter.default.addObserver(self, selector: #selector(paneResized), name: NSView.frameDidChangeNotification, object: pane)
        NotificationCenter.default.addObserver(self, selector: #selector(paneResized), name: NSView.frameDidChangeNotification, object: overlay)
        pane.postsFrameChangedNotifications = true
        overlay.postsFrameChangedNotifications = true
        paneResized()
    }

    /// Whether the split view hides the pane, no matter if the window is visible.
    private var paneIsHidden: Bool {
        sequence(first: pane, next: \.superview).prefix { $0 !== split.view }.contains { $0.isHidden }
    }

    @objc func paneResized() {
        overlay.layoutSubtreeIfNeeded()
        // The window may be attached before it gets its size
        guard overlay.bounds.width > pane.frame.width else { return }
        let visible = pane.convert(pane.bounds, to: overlay).intersection(overlay.bounds)
        let width = visible.isNull || paneIsHidden ? 0 : visible.width
        if width != lastWidth {
            lastWidth = width
            onPaneWidth?(width)
        }
    }

    @objc(setAccent:background:)
    func setAccent(_ accent: NSColor, background: NSColor) {
        model.accent = Color(nsColor: accent)
        toolbarItems.values.filter { $0.style == .prominent }.forEach { $0.backgroundTintColor = accent }
    }

    @objc(updateAction:)
    func update(_ action: PLAction) {
        let state = ShellModel.ActionState(
            title: action.title, toolTip: action.toolTip, enabled: action.enabled, visible: action.visible, checked: action.checked)
        guard model.actions[action.identifier] != state else { return }
        model.actions[action.identifier] = state
        if let item = toolbarItems[action.identifier] { refresh(item, state) }
    }

    @objc(setPaneVisible:animated:)
    func setPaneVisible(_ visible: Bool, animated: Bool) {
        guard animated else {
            paneItem.isCollapsed = !visible
            if window != nil { paneResized() }
            return
        }
        NSAnimationContext.runAnimationGroup { _ in
            paneItem.animator().isCollapsed = !visible
        } completionHandler: { [weak self] in
            // Collapsing ends with hiding the pane, which doesn't change its frame
            MainActor.assumeIsolated { self?.paneResized() }
        }
    }

    // MARK: Toolbar

    func reloadToolbar() {
        guard let toolbar = window?.toolbar else { return }
        toolbarItems.removeAll()
        while !toolbar.items.isEmpty { toolbar.removeItem(at: 0) }
        for (index, id) in toolbarIdentifiers.enumerated() { toolbar.insertItem(withItemIdentifier: id, at: index) }
    }

    func image(for id: String, checked: Bool) -> NSImage { NSImage() }

    private func refresh(_ item: NSToolbarItem, _ state: ShellModel.ActionState) {
        item.label = state.title
        item.toolTip = state.toolTip
        item.isEnabled = state.enabled
        item.isHidden = !state.visible
        item.image = image(for: item.itemIdentifier.rawValue, checked: state.checked)
        item.image?.accessibilityDescription = state.title
    }

    func button(_ id: String, prominent: Bool = false) -> NSToolbarItem {
        configure(NSToolbarItem(itemIdentifier: .init(id)), id, prominent: prominent)
    }

    func menuButton(_ id: String, prominent: Bool = false, primaryAction: Bool = false) -> NSToolbarItem {
        let item = NSMenuToolbarItem(itemIdentifier: .init(id))
        item.showsIndicator = true
        item.menu = menuProvider?(id) ?? NSMenu()
        configure(item, id, prominent: prominent)
        if !primaryAction { item.action = nil }
        return item
    }

    @discardableResult
    private func configure(_ item: NSToolbarItem, _ id: String, prominent: Bool) -> NSToolbarItem {
        item.isBordered = true
        item.autovalidates = false
        item.target = self
        item.action = #selector(toolbarAction)
        if prominent {
            item.style = .prominent
            item.backgroundTintColor = NSColor(model.accent)
        }
        toolbarItems[id] = item
        refresh(item, model.state(id))
        return item
    }

    @objc private func toolbarAction(_ sender: NSToolbarItem) { onAction?(sender.itemIdentifier.rawValue) }

    func validateToolbarItem(_ item: NSToolbarItem) -> Bool { model.state(item.itemIdentifier.rawValue).enabled }

    func item(for id: String) -> NSToolbarItem? { nil }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarIdentifiers }
    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarIdentifiers }
    func toolbar(
        _ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        if id == .paneSeparator {
            return NSTrackingSeparatorToolbarItem(identifier: id, splitView: split.splitView, dividerIndex: 0)
        }
        return item(for: id.rawValue)
    }
}

extension NSToolbarItem.Identifier {
    static let paneSeparator = NSToolbarItem.Identifier("pane-separator")
}

/// Prominent toolbar items draw template images in white, which is hard to read on a bright accent color.
private func tinted(_ image: NSImage, _ color: NSColor) -> NSImage {
    NSImage(size: image.size, flipped: false) { rect in
        image.draw(in: rect)
        color.set()
        rect.fill(using: .sourceIn)
        return true
    }
}

/// Gives toolbar items that share a piece of glass some room.
private func padded(_ image: NSImage) -> NSImage {
    let padding: CGFloat = 2
    let result = NSImage(size: NSSize(width: image.size.width + 2 * padding, height: image.size.height), flipped: false) { rect in
        image.draw(in: rect.insetBy(dx: padding, dy: 0))
        return true
    }
    result.isTemplate = true
    return result
}

private func symbol(_ name: String, size: CGFloat? = nil) -> NSImage {
    let image = NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage()
    guard let size else { return image }
    return image.withSymbolConfiguration(.init(pointSize: size, weight: .regular)) ?? image
}

final class HomeShell: Shell, PLHomeShell {
    static let inspectorWidth: CGFloat = 200

    let home = HomeModel()
    private let inspector = NSViewController()
    private var inspectorItem: NSSplitViewItem!

    override var paneItem: NSSplitViewItem { inspectorItem }

    override var toolbarIdentifiers: [NSToolbarItem.Identifier] {
        [.init("news"), .flexibleSpace, .init("help"), .init("folders"), .init("settings"), .init("update"), .init("cat"), .init("add"), .paneSeparator]
    }

    override init() {
        super.init()
        content.view = NSView()
        inspector.view = NSView()

        let contentItem = NSSplitViewItem(viewController: content)
        contentItem.titlebarSeparatorStyle = .none
        inspectorItem = NSSplitViewItem(inspectorWithViewController: inspector)
        inspectorItem.minimumThickness = Self.inspectorWidth
        inspectorItem.maximumThickness = Self.inspectorWidth
        inspectorItem.titlebarSeparatorStyle = .none
        split.addSplitViewItem(contentItem)
        split.addSplitViewItem(inspectorItem)
    }

    override func attach(to window: NSWindow, in view: NSView) {
        super.attach(to: window, in: view)
        window.titleVisibility = .hidden

        // Glass inside of the inspector's own glass is flattened and doesn't respond to presses, so the controls go on top of it.
        let controls = PassiveHostingView(rootView: InspectorView(shell: model, home: home))
        controls.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(controls)
        NSLayoutConstraint.activate([
            controls.leadingAnchor.constraint(equalTo: inspector.view.leadingAnchor),
            controls.widthAnchor.constraint(equalToConstant: Self.inspectorWidth),
            controls.topAnchor.constraint(equalTo: overlay.topAnchor),
            controls.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),
        ])

        let account = PassiveHostingView(rootView: AccountView(shell: model, home: home))
        account.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(account)
        NSLayoutConstraint.activate([
            account.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: 27),
            account.bottomAnchor.constraint(equalTo: overlay.bottomAnchor, constant: -24.5),
        ])
    }

    override func image(for id: String, checked: Bool) -> NSImage {
        switch id {
        case "news": symbol("newspaper")
        case "help": symbol("questionmark.circle")
        case "folders": symbol("folder")
        case "settings": padded(symbol("slider.horizontal.3", size: 16.5))
        case "update": padded(symbol("icloud.and.arrow.down", size: 16.5))
        case "cat": padded(symbol(checked ? "cat.fill" : "cat", size: 16.5))
        case "add": tinted(PLImages.glyphNamed("new", size: 21), .black.withAlphaComponent(0.65))
        default: NSImage()
        }
    }

    override func item(for id: String) -> NSToolbarItem? {
        switch id {
        case "news":
            let item = button(id)
            item.isNavigational = true
            return item
        case "help", "folders":
            return menuButton(id)
        case "settings", "update", "cat":
            // Neighbouring items share one piece of glass. An NSToolbarItemGroup would do so too, but doesn't respond to presses.
            return button(id)
        case "add":
            let item = button(id, prominent: true)
            item.visibilityPriority = .high
            return item
        default:
            return nil
        }
    }

    func setInstanceName(_ name: String, icon: NSImage?, selected: Bool, running: Bool) {
        home.name = name
        home.icon = icon
        home.selected = selected
        home.running = running
    }

    func setDetails(_ details: [String]) { home.details = details }

    func setAccountName(_ name: String, portrait: NSImage?) {
        home.accountName = name
        home.portrait = portrait
    }

}

final class SidebarShell: Shell, PLSidebarShell {
    let sidebar = SidebarModel()
    var onSelect: ((Int) -> Void)?
    private let list = NSViewController()
    private var actions: [String] = []

    private var listItem: NSSplitViewItem!
    override var paneItem: NSSplitViewItem { listItem }

    override var toolbarIdentifiers: [NSToolbarItem.Identifier] {
        [.paneSeparator, .flexibleSpace] + actions.map { $0.isEmpty ? .space : .init($0) }
    }

    override init() {
        super.init()
        content.view = NSView()
        list.view = NSHostingView(rootView: SidebarView(shell: model, sidebar: sidebar) { [weak self] in self?.onSelect?($0) })

        listItem = NSSplitViewItem(sidebarWithViewController: list)
        listItem.minimumThickness = 190
        listItem.maximumThickness = 190
        listItem.canCollapse = false
        let contentItem = NSSplitViewItem(viewController: content)
        contentItem.titlebarSeparatorStyle = .none
        split.addSplitViewItem(listItem)
        split.addSplitViewItem(contentItem)
    }

    override func image(for id: String, checked: Bool) -> NSImage {
        switch id {
        case "launch": tinted(symbol("play.fill"), .black.withAlphaComponent(0.7))
        case "restart": symbol("arrow.clockwise")
        case "kill": PLImages.glyphNamed("kill", size: 21)
        case "help": symbol("questionmark")
        default: NSImage()
        }
    }

    override func item(for id: String) -> NSToolbarItem? {
        id == "launch" ? menuButton(id, prominent: true, primaryAction: true) : button(id)
    }

    func setPages(_ pages: [PLPage]) { sidebar.pages = pages }
    func selectRow(_ row: Int) { sidebar.selection = row }

    func setTitle(_ title: String, subtitle: String) {
        window?.title = title
        window?.subtitle = subtitle
    }

    func setToolbarActions(_ identifiers: [String]) {
        guard actions != identifiers else { return }
        actions = identifiers
        reloadToolbar()
    }
}
