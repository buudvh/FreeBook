import Foundation
import Darwin

/// Dọn các fd "mồ côi" mà LiveContainer mở thừa khi app ở nền — lỗi `Dead10ccFix` của nó (chỉ cài khi app chạy
/// **Shared App** hoặc Multitask): cứ ~2 giây nó mở lại mọi file app đang mở mà không đóng (~30 fd / phút mỗi file,
/// cả file hệ thống `collator.dat`, `Dictionary.dat`, `default.metallib`). App không sửa được LiveContainer nên chữa
/// triệu chứng ở đây để chạy Shared App vẫn nghe lâu được.
///
/// Một fd chỉ bị đóng khi thoả **hết**:
/// 1. là file thường, không phải SQLite (`.db`, `.sqlite`, `-wal`, `-shm`, `-journal`) và không nằm dưới `/dev/`;
/// 2. mở chỉ-đọc, không có `FD_CLOEXEC`, vị trí đọc 0 (chưa đọc byte nào);
/// 3. cùng file (device + inode) có ít nhất `minimumPileSize` fd như vậy — một đống bản thừa;
/// 4. lần quét trước đã thấy đúng fd đó, cùng file, từ ít nhất `minimumOrphanAge` giây — loại các lần mở ngắn
///    hợp lệ (vd đọc chương từ `.bin`);
/// 5. không phải fd số nhỏ nhất của đống (luôn chừa lại một, phòng đó là bản gốc).
///
/// **Nhịp dọn** (1.3.1308, anh Bửu: "app chạy trong LiveContainer ở chế độ Shared App bạn fix được không"; log 1.3.1304
/// cạn 10.240 / 10.240 fd sau khoảng một giờ ở nền ⇒ nhập giọng vtts, nạp giọng dự phòng, lưu nghĩa từ, đọc chương đều
/// hỏng): trước chỉ dọn mỗi `chunkInterval` đoạn TTS phát qua `playAudioData` — nhạc, phim, TTS đang lỗi / tạm dừng thì
/// không dọn. Nay `FileDescriptorCensus` còn gọi `sweepIfNeeded` theo đồng hồ mỗi `timerInterval` giây (chạy cả ở nền
/// khi app còn được chạy), và gọi `sweepUrgently` khi một lần mở file hỏng vì hết fd hoặc khi app quay lại màn hình với
/// ≥ `urgentActiveThreshold` fd: đống từ `urgentPileSize` fd trở lên thì chắc chắn là rò ⇒ đóng ngay (trừ fd nhỏ nhất),
/// không chờ điều kiện 4.
///
/// Chỉ chạy trên queue của `FileDescriptorCensus`, khi công tắc "Tự dọn file mở thừa" (`enabledKey`, mặc định bật) đang
/// bật. Log: dọn khẩn ghi một dòng `[FD] dọn khẩn …` (`logAlways`); dọn định kỳ không ghi từng lần (1.3.602 tắt log `[FD]`
/// định kỳ) mà cộng dồn, báo một dòng `[FD] đã tự dọn …` (theo công tắc log) khi app quay lại màn hình.
enum FileDescriptorSweeper {
    static let enabledKey = "fdSweeperEnabled"
    /// Cứ bấy nhiêu đoạn audio thì xét dọn một lần (~1 phút với TTS online).
    static let chunkInterval = 20
    /// Nhịp dọn theo đồng hồ, không phụ thuộc TTS (1.3.1308).
    static let timerInterval: TimeInterval = 60
    /// App quay lại màn hình mà tổng fd từ mức này ⇒ dọn khẩn ngay, không chờ nhịp đồng hồ.
    static let urgentActiveThreshold = 1_000
    private static let sweepThreshold = 500
    private static let minimumPileSize = 4
    private static let minimumOrphanAge: TimeInterval = 45
    /// Dọn khẩn: đống từ chừng này fd cùng một file mới đóng (đoạn mở hợp lệ không bao giờ mở một file nhiều vậy).
    private static let urgentPileSize = 50
    /// Hai lần dọn khẩn cách nhau ít nhất chừng này giây — mỗi lần mở file hỏng đều gọi vào.
    private static let urgentMinimumGap: TimeInterval = 5
    private static let excludedPathMarkers = [".db", ".sqlite", "-wal", "-shm", "-journal"]

    private struct FileIdentity: Hashable {
        let device: Int32
        let inode: UInt64
    }

    private struct Sighting {
        let identity: FileIdentity
        let firstSeen: TimeInterval
    }

    /// Các fd ứng viên của cùng một file, sắp tăng dần.
    private struct Pile {
        let identity: FileIdentity
        let path: String
        let fds: [Int32]
    }

    /// fd ứng viên → file + lần đầu thấy. Chỉ đổi trên queue của census.
    private static var sightings: [Int32: Sighting] = [:]
    /// Số fd dọn định kỳ đã đóng theo nhóm đường dẫn (`FileDescriptorCensus.normalize`) từ lần báo trước.
    private static var closedSinceReport: [String: Int] = [:]
    private static var lastUrgentSweep: TimeInterval = -.infinity

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    /// Dọn định kỳ (nhịp đồng hồ / nhịp đoạn TTS). Chỉ gọi trên queue của `FileDescriptorCensus`. `total`/`soft`: tổng
    /// fd vừa đếm và giới hạn quét.
    static func sweepIfNeeded(total: Int, soft: Int) {
        guard isEnabled, total >= sweepThreshold else {
            sightings.removeAll()
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        var nextSightings: [Int32: Sighting] = [:]
        for pile in piles(soft: soft) {
            var closed = 0
            for fd in pile.fds {
                let previous = sightings[fd]
                let firstSeen = previous?.identity == pile.identity ? (previous?.firstSeen ?? now) : now
                let removable = pile.fds.count >= minimumPileSize && fd != pile.fds[0]
                    && now - firstSeen >= minimumOrphanAge
                if removable, close(fd) == 0 {
                    closed += 1
                } else {
                    nextSightings[fd] = Sighting(identity: pile.identity, firstSeen: firstSeen)
                }
            }
            if closed > 0 {
                closedSinceReport[FileDescriptorCensus.normalize(pile.path), default: 0] += closed
            }
        }
        sightings = nextSightings
    }

    /// Dọn khẩn: đóng ngay mọi đống từ `urgentPileSize` fd (trừ fd nhỏ nhất của đống). Chỉ gọi trên queue của
    /// `FileDescriptorCensus`; `reason` đi vào dòng log.
    static func sweepUrgently(soft: Int, reason: String) {
        guard isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastUrgentSweep >= urgentMinimumGap else { return }
        lastUrgentSweep = now
        var closedByFile: [String: Int] = [:]
        for pile in piles(soft: soft) where pile.fds.count >= urgentPileSize {
            let name = FileDescriptorCensus.normalize(pile.path)
            for fd in pile.fds.dropFirst() where close(fd) == 0 {
                closedByFile[name, default: 0] += 1
                sightings[fd] = nil
            }
        }
        let closed = closedByFile.values.reduce(0, +)
        guard closed > 0 else { return }
        AppLogger.shared.logAlways("[FD] dọn khẩn (\(reason)): đóng \(closed) fd mở thừa · \(summary(closedByFile))")
    }

    /// Một dòng tổng số fd dọn định kỳ đã đóng từ lần báo trước (gọi khi app quay lại màn hình). Chỉ gọi trên queue của
    /// `FileDescriptorCensus`.
    static func reportClosed() {
        guard !closedSinceReport.isEmpty else { return }
        let closed = closedSinceReport.values.reduce(0, +)
        AppLogger.shared.log("[FD] đã tự dọn \(closed) fd mở thừa từ lần báo trước · \(summary(closedSinceReport))")
        closedSinceReport.removeAll()
    }

    private static func summary(_ closedByFile: [String: Int]) -> String {
        closedByFile
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(6)
            .map { "\($0.key)×\($0.value)" }
            .joined(separator: ", ")
    }

    /// Gom fd thoả điều kiện 1–2 theo file.
    private static func piles(soft: Int) -> [Pile] {
        var fdsByIdentity: [FileIdentity: [Int32]] = [:]
        var paths: [FileIdentity: String] = [:]
        var pathBuffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        for fd in Int32(3)..<Int32(soft) where fcntl(fd, F_GETFD) != -1 {
            guard let candidate = orphanCandidate(fd, pathBuffer: &pathBuffer) else { continue }
            fdsByIdentity[candidate.identity, default: []].append(fd)
            paths[candidate.identity] = candidate.path
        }
        return fdsByIdentity.map { Pile(identity: $0.key, path: paths[$0.key] ?? "?", fds: $0.value.sorted()) }
    }

    /// fd thoả điều kiện 1–2 thì trả file của nó, không thì `nil`. Chỉ dùng `fstat`/`fcntl`/`lseek` (không dời vị trí).
    private static func orphanCandidate(_ fd: Int32, pathBuffer: inout [CChar]) -> (identity: FileIdentity, path: String)? {
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        let flags = fcntl(fd, F_GETFL)
        let descriptorFlags = fcntl(fd, F_GETFD)
        guard flags != -1, flags & O_ACCMODE == O_RDONLY,
              descriptorFlags != -1, descriptorFlags & FD_CLOEXEC == 0,
              lseek(fd, 0, SEEK_CUR) == 0,
              fcntl(fd, F_GETPATH, &pathBuffer) != -1 else { return nil }
        let path = String(cString: pathBuffer)
        guard !path.hasPrefix("/dev/"),
              !excludedPathMarkers.contains(where: { path.contains($0) }) else { return nil }
        return (FileIdentity(device: info.st_dev, inode: info.st_ino), path)
    }
}
