import Foundation
import Darwin

/// Trả lại dung lượng của các đoạn **không còn dùng** trong một file mà không dời byte nào khác (1.3.1364 — màn "Chương đã
/// tải"): `fcntl(F_PUNCHHOLE)` của APFS bỏ khối đĩa của đoạn, đọc lại ra toàn byte 0, kích thước logic giữ nguyên.
///
/// Vì sao không ghi lại file `.bin` cho gọn: mọi chương trỏ vào file bằng `(offset, length)` lưu ở `ChapterStore`, và các
/// đường ghi (Reader / TTS đọc trước, tải truyện, khôi phục, đổi nguồn) ghi byte **trước** rồi mới ghi offset. Ghi lại file
/// chen vào khe đó là offset trỏ nhầm sang chữ chương khác. Đục lỗ không đổi offset của ai ⇒ không có khe nào để lệch.
///
/// - Lỗ phải thẳng khối của hệ tệp (`f_bsize`, APFS 4096): mỗi đoạn chỉ đục phần **trong** đã làm tròn — đầu / đuôi lẻ của
///   đoạn giữ lại. Nối các đoạn liền nhau trước khi gọi để phần lẻ ít nhất.
/// - Hệ tệp không hỗ trợ / lỗi ⇒ log `❌`, trả số byte đã đục được (có thể 0). Chỗ gọi không phải lùi gì: dữ liệu vẫn đúng,
///   chỉ chưa trả dung lượng.
enum FileHolePunchEngine {
    /// `F_PUNCHHOLE` của `<sys/fcntl.h>` (xnu). Ghi số thay vì dựa vào tên được nhập sang Swift.
    private static let punchHoleCommand: Int32 = 99

    /// Bố cục y `struct fpunchhole` (`fp_flags`, `reserved`, `fp_offset`, `fp_length`).
    private struct PunchHoleArgs {
        var flags: UInt32 = 0
        var reserved: UInt32 = 0
        var offset: Int64
        var length: Int64
    }

    /// Đục lỗ các đoạn `ranges` (byte, nửa mở) của `fileURL`; trả tổng số byte đã đục. File không mở được ⇒ ném.
    static func punch(fileURL: URL, ranges: [Range<Int64>]) throws -> Int64 {
        let fd = open(fileURL.path, O_RDWR)
        guard fd >= 0 else {
            throw NSError(
                domain: NSPOSIXErrorDomain,
                code: Int(errno),
                userInfo: [NSLocalizedDescriptionKey: "Không mở được file để trả dung lượng (errno \(errno))"]
            )
        }
        defer { close(fd) }

        var fsInfo = statfs()
        let blockSize: Int64 = (fstatfs(fd, &fsInfo) == 0 && fsInfo.f_bsize > 0) ? Int64(fsInfo.f_bsize) : 4096

        var punched: Int64 = 0
        var failedCount = 0
        var firstErrno: Int32 = 0
        for range in ranges {
            let start = (range.lowerBound + blockSize - 1) / blockSize * blockSize
            let end = range.upperBound / blockSize * blockSize
            guard end > start else { continue }
            var args = PunchHoleArgs(offset: start, length: end - start)
            let result = withUnsafeMutablePointer(to: &args) { pointer in
                fcntl(fd, punchHoleCommand, UnsafeMutableRawPointer(pointer))
            }
            if result == 0 {
                punched += end - start
            } else {
                failedCount += 1
                if firstErrno == 0 { firstErrno = errno }
            }
        }
        if failedCount > 0 {
            AppLogger.shared.log("❌ [ChapterRemove] Đục lỗ lỗi \(failedCount)/\(ranges.count) đoạn (errno \(firstErrno))")
        }
        return punched
    }

    /// Dung lượng đĩa thật của file (khối đã cấp phát) — đọc mới mỗi lần, không qua bộ nhớ đệm của `URL`.
    static func allocatedSize(of fileURL: URL) -> Int64 {
        let fresh = URL(fileURLWithPath: fileURL.path)
        let values = try? fresh.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey])
        return Int64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
    }

    /// `ranges` trừ đi mọi đoạn của `keeping` (cả hai đã hoặc chưa nối) — kết quả đã nối, xếp tăng dần, bỏ đoạn rỗng.
    static func subtracting(_ ranges: [Range<Int64>], keeping: [Range<Int64>]) -> [Range<Int64>] {
        let keep = merged(keeping)
        var result: [Range<Int64>] = []
        for range in merged(ranges) {
            var cursor = range.lowerBound
            for kept in keep where kept.upperBound > cursor && kept.lowerBound < range.upperBound {
                if kept.lowerBound > cursor {
                    result.append(cursor..<kept.lowerBound)
                }
                cursor = max(cursor, kept.upperBound)
                if cursor >= range.upperBound { break }
            }
            if cursor < range.upperBound {
                result.append(cursor..<range.upperBound)
            }
        }
        return result
    }

    /// Nối các đoạn chồng / liền nhau, xếp tăng dần.
    static func merged(_ ranges: [Range<Int64>]) -> [Range<Int64>] {
        let sorted = ranges.filter { !$0.isEmpty }.sorted { $0.lowerBound < $1.lowerBound }
        var result: [Range<Int64>] = []
        for range in sorted {
            if let last = result.last, range.lowerBound <= last.upperBound {
                result[result.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
            } else {
                result.append(range)
            }
        }
        return result
    }
}
