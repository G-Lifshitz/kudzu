import SwiftUI
import UniformTypeIdentifiers

/// What there is to choose about the picture, and the picture as it stands.
final class ShareModel: ObservableObject {
    struct Display { let name: String, card: Postcard, wallpaper: () -> CGImage? }

    let displays: [Display]
    private let line: String
    @Published var chosen = 0 { didSet { draw() } }
    @Published var hasCaption = true { didSet { draw() } }
    /// Off to begin with: it could be a photo of someone.
    @Published var hasWallpaper = false { didSet { draw() } }
    @Published private(set) var image: CGImage?
    @Published private(set) var noWallpaper = false

    init(_ displays: [Display], caption: String) { self.displays = displays; line = caption; draw() }

    private func draw() {
        guard displays.indices.contains(chosen) else { return }
        var card = displays[chosen].card
        card.wallpaper = hasWallpaper ? displays[chosen].wallpaper() : nil
        card.caption = hasCaption ? line : nil
        noWallpaper = hasWallpaper && card.wallpaper == nil
        image = card.image()
    }

    var png: Data? { image.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) } }

    func copy(to board: NSPasteboard = .general) {
        guard let png else { return }
        board.clearContents(); board.setData(png, forType: .png)
    }
}

struct SharedPicture: Transferable {
    let model: ShareModel
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { try $0.model.png ?? { throw CocoaError(.fileWriteUnknown) }() }
    }
}

final class ShareWindow: NSWindow {
    init(_ model: ShareModel) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 680, height: 600), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        title = "Share a Picture"
        let host = NSHostingController(rootView: SharePage(model: model) { [weak self] in self?.save(model) })
        host.sizingOptions = []
        contentViewController = host
        contentMinSize = NSSize(width: 520, height: 460)
        setContentSize(NSSize(width: 680, height: 600))
        center()
    }

    /// The picture is big, so it's not kept for longer than it's looked at.
    var onClose: () -> Void = {}
    override func close() {
        super.close()
        contentViewController = nil
        onClose()
    }

    private func save(_ model: ShareModel) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Overgrown Desktop"
        panel.beginSheetModal(for: self) { [weak self] answer in
            guard answer == .OK, let url = panel.url else { return }
            do {
                guard let png = model.png else { throw CocoaError(.fileWriteUnknown) }
                try png.write(to: url, options: .atomic)
            } catch { if let self { NSAlert(error: error).beginSheetModal(for: self) } }
        }
    }
}

struct SharePage: View {
    @ObservedObject var model: ShareModel
    let save: () -> Void
    @State private var copied = false

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let image = model.image {
                    Image(nsImage: NSImage(cgImage: image, size: .zero)).resizable().interpolation(.high).scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 6)).shadow(radius: 4, y: 2)
                        .accessibilityLabel("Picture of your desktop, without file names")
                } else { Text("The picture couldn't be made.").foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).padding(20)
            Form {
                if model.displays.count > 1 {
                    Picker("Display", selection: $model.chosen) { ForEach(model.displays.indices, id: \.self) { Text(model.displays[$0].name).tag($0) } }
                }
                Toggle("Caption", isOn: $model.hasCaption)
                Toggle(isOn: $model.hasWallpaper) {
                    Text("Your wallpaper")
                    if model.noWallpaper { Text("This wallpaper can't be read, so the picture has a plain sky.") }
                }
            }
            .formStyle(.grouped).scrollDisabled(true).fixedSize(horizontal: false, vertical: true)
            HStack {
                Label("File names and previews are never included.", systemImage: "lock").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button(copied ? "Copied" : "Copy") {
                    model.copy(); copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                }
                ShareLink(item: SharedPicture(model: model), preview: SharePreview("Overgrown desktop")) { Text("Share…") }
                Button("Save…", action: save).keyboardShortcut(.defaultAction)
            }
            .disabled(model.image == nil)
            .padding([.horizontal, .bottom], 20).padding(.top, 4)
        }
    }
}
