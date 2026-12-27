import UIKit
import UniformTypeIdentifiers

/// Tiện ích chia sẻ: nhận link, video (hoặc file chữ) từ app khác, cất vào App Group rồi mở app bằng `tangcongcac://`.
///
/// Video đi đường này vì app Ảnh không đưa app chỉ khai kiểu file vào bảng Chia sẻ. Sách, truyện tranh… vẫn đi qua kiểu file
/// khai ở app chính; đừng cho tiện ích nhận thêm, kẻo app hiện hai lần.
///
/// Apple không hỗ trợ chính thức việc tiện ích chia sẻ mở app, nên lượt chia sẻ luôn được cất trước: mở không được thì app
/// xử lý ở lần mở kế tiếp.
@objc(ShareViewController)
final class ShareViewController: UIViewController {
    private enum Content {
        case link(String)
        case file(URL)
        case movie(NSItemProvider, type: String)
    }

    private static let transferFailedMessage =
        "Không chuyển được file. Hãy lưu file vào app Tệp, rồi mở Tàng Công Các và nhập ở Kệ › nút +."

    private let messageLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var hasStarted = false

    override func viewDidLoad() {
        super.viewDidLoad()
        buildCard()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasStarted else { return }
        hasStarted = true
        Task { await run() }
    }

    // MARK: - Xử lý

    private func run() async {
        guard let content = await loadContent() else {
            showMessage("Không thấy link hay file nào để gửi sang Tàng Công Các.")
            return
        }
        let id = UUID()
        var link: String?
        let isSaved: Bool
        switch content {
        case .link(let value):
            link = value
            isSaved = IncomingShareHandoff.save(id: id, link: value, file: nil)
        case .file(let url):
            isSaved = await Task.detached(priority: .userInitiated) {
                let isAccessing = url.startAccessingSecurityScopedResource()
                defer { if isAccessing { url.stopAccessingSecurityScopedResource() } }
                return IncomingShareHandoff.save(id: id, link: nil, file: url)
            }.value
            guard isSaved else {
                showMessage(Self.transferFailedMessage)
                return
            }
        case .movie(let provider, let type):
            messageLabel.text = "Đang chuyển video…"
            isSaved = await saveMovie(from: provider, type: type, id: id)
            guard isSaved else {
                showMessage(Self.transferFailedMessage)
                return
            }
        }
        guard let target = IncomingShareHandoff.openURL(id: id, link: link) else { return }
        if await openApp(target) {
            finish()
        } else if isSaved {
            showMessage("Đã nhận. Mở Tàng Công Các để xem tiếp.")
        } else {
            showMessage("Không mở được Tàng Công Các. Hãy chép link, vào Kệ › nút + › Từ URL rồi dán.")
        }
    }

    /// Hệ thống đưa video thành file tạm, chỉ còn trong lúc hàm trả lời chạy ⇒ chép sang App Group ngay tại đó. Chép theo
    /// file, không đọc vào bộ nhớ: tiện ích chia sẻ bị giới hạn bộ nhớ rất thấp.
    private func saveMovie(from provider: NSItemProvider, type: String, id: UUID) async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            _ = provider.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
                continuation.resume(returning: url.map { IncomingShareHandoff.save(id: id, link: nil, file: $0) } ?? false)
            }
        }
    }

    /// Video trước (kèm lời nhắn có link thì vẫn là gửi video), rồi link, chữ có link, file.
    private func loadContent() async -> Content? {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let providers = items.flatMap { $0.attachments ?? [] }
        for provider in providers {
            let movieType = provider.registeredTypeIdentifiers.first { UTType($0)?.conforms(to: .movie) == true }
            if let movieType { return .movie(provider, type: movieType) }
        }
        var file: URL?
        for type in [UTType.url, .plainText] {
            for provider in providers where provider.hasItemConformingToTypeIdentifier(type.identifier) {
                guard let item = try? await provider.loadItem(forTypeIdentifier: type.identifier) else { continue }
                if let url = item as? URL {
                    if url.isFileURL {
                        file = file ?? url
                    } else if IncomingShareHandoff.isWebURL(url) {
                        return .link(url.absoluteString)
                    }
                    continue
                }
                let text = (item as? String) ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
                if let text, let link = IncomingShareHandoff.webLink(in: text) { return .link(link) }
            }
        }
        return file.map { Content.file($0) }
    }

    // MARK: - Mở app

    private func openApp(_ url: URL) async -> Bool {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                if await open(url, with: application) { return true }
                break
            }
            responder = current.next
        }
        return openWithWorkspace(url)
    }

    /// `UIApplication.open` bị trình biên dịch chặn trong extension ⇒ gọi qua selector.
    private func open(_ url: URL, with application: UIApplication) async -> Bool {
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        guard application.responds(to: selector), let implementation = application.method(for: selector) else { return false }
        typealias Completion = @convention(block) (Bool) -> Void
        typealias OpenFunction = @convention(c) (NSObject, Selector, NSURL, NSDictionary, Completion?) -> Void
        let function = unsafeBitCast(implementation, to: OpenFunction.self)
        return await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            function(application, selector, url as NSURL, NSDictionary()) { continuation.resume(returning: $0) }
        }
    }

    /// Lối dự phòng khi chuỗi responder không mở được. App cài ngoài App Store nên dùng được API riêng; thiếu lớp / hàm
    /// thì coi như không mở được.
    private func openWithWorkspace(_ url: URL) -> Bool {
        let defaultSelector = NSSelectorFromString("defaultWorkspace")
        let openSelector = NSSelectorFromString("openURL:")
        guard let workspaceClass = NSClassFromString("LSApplicationWorkspace") as? NSObject.Type,
              workspaceClass.responds(to: defaultSelector),
              let workspace = workspaceClass.perform(defaultSelector)?.takeUnretainedValue() as? NSObject,
              workspace.responds(to: openSelector),
              let implementation = workspace.method(for: openSelector) else { return false }
        typealias OpenFunction = @convention(c) (NSObject, Selector, NSURL) -> Bool
        return unsafeBitCast(implementation, to: OpenFunction.self)(workspace, openSelector, url as NSURL)
    }

    @objc private func finish() {
        extensionContext?.completeRequest(returningItems: nil)
    }

    // MARK: - Giao diện

    private func showMessage(_ text: String) {
        spinner.stopAnimating()
        messageLabel.text = text
        closeButton.isHidden = false
    }

    private func buildCard() {
        view.backgroundColor = UIColor.black.withAlphaComponent(0.25)
        let card = UIView()
        card.backgroundColor = .secondarySystemBackground
        card.layer.cornerRadius = 16
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        messageLabel.text = "Đang mở Tàng Công Các…"
        messageLabel.font = .preferredFont(forTextStyle: .body)
        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center
        closeButton.setTitle("Đóng", for: .normal)
        closeButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        closeButton.addTarget(self, action: #selector(finish), for: .touchUpInside)
        closeButton.isHidden = true
        spinner.startAnimating()

        let stack = UIStackView(arrangedSubviews: [spinner, messageLabel, closeButton])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 280),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
        ])
    }
}
