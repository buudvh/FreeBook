# Quy chuẩn UI: header, toolbar, màu nhấn

> Tách nguyên văn từ `rules.md` §5.4, thẩm quyền ngang `rules.md`.

## 5.4. SwiftUI Rules

*   **Tên**: Chuẩn hoá kích thước Header, Toolbar Icon và khoảng cách nút bấm
*   **Loại quy tắc**: **Normative Rule**
*   **Mô tả**:
    *   **Kích thước Icon Header chuẩn**: Mọi icon trên Header, NavigationBar, Toolbar của toàn bộ các màn hình bắt buộc dùng font `.system(size: 17, weight: .semibold)` (tương đương chuẩn Apple SF Pro Header Action). Nghiêm cấm dùng icon tùy tiện (`.title3` 20pt, 13pt, 14pt hoặc default regular).
    *   **Khung chạm (Hitbox) & Khoảng cách (Spacing)**:
        *   Custom Header Bar / Toolbar: Khoảng cách giữa các nút liền kề tối thiểu **`6pt`**; khung chạm (hitbox) tối thiểu **`36 x 36pt`** (khuyến nghị **`36 x 38pt`**).
        *   **Cụm nút đứng liền nhau** (1.3.665, người dùng duyệt): gộp vào **một** `ToolbarItem`/`HStack` cách nhau **`2pt`**, khung icon rộng **`32pt`** (`HeaderButtonMetrics`), icon vẫn 17pt; nút tròn có nền giữ 38, cách **`4pt`**. Ngoại lệ giữ chuẩn `6pt`/36 ở dòng trên: header Reader và cụm nút phải của trình phát video.
        *   Nút tròn (Circle button): Kích thước chuẩn **`38 x 38pt`** (icon 17pt semibold).
        *   Nút dạng viên thuốc (Pill/Capsule button) cùng hàng: Chiều cao chuẩn **`38pt`** (`frame(height: 38)`, `cornerRadius: 19`).
        *   Nút Quay lại (Back button): Khung bấm mở rộng tối thiểu **`38 x 44pt`** để chạm dễ dàng.
        *   Menu phụ / mục lục chương lồng bên trong: Kích thước icon chuẩn **`14pt semibold`**, frame tối thiểu **`32 x 32pt`**, spacing tối thiểu **`4pt`**.
*   **Lý do**: Đảm bảo trải nghiệm thị giác đồng nhất, cân đối thẩm mỹ trên toàn app và ngăn chặn tình trạng nút bấm quá sát nhau hoặc icon lệch kích thước khi bổ sung màn hình mới.
*   **Ví dụ đúng**:
    ```swift
    // Navigation Toolbar icon chuẩn
    ToolbarItem(placement: .primaryAction) {
        Button(action: showOptions) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 17, weight: .semibold))
        }
    }

    // Custom Header HStack
    HStack(spacing: 6) {
        Button(action: openSearch) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 36, height: 38)
        }
    }
    ```
*   **Ví dụ sai**:
    ```swift
    // Icon quá nhỏ, quá lớn hoặc thiếu semibold
    Image(systemName: "ellipsis.circle")
    Image(systemName: "gearshape")
        .font(.title3) // 20pt, quá to
    HStack(spacing: 2) { ... } // Dính sát, khó bấm
    ```

*   **Tên**: Không tô nền đặc bằng màu nhấn
*   **Loại quy tắc**: **Normative Rule** (cưỡng chế bởi `check_architecture.py` — luật `WHITE_TINT_FILL`)
*   **Mô tả**: Trước 1.3.678 `MainTabView` đặt `.tint(.white)` toàn cục, nên `Color.accentColor` và `.borderedProminent` không kèm `.tint(…)` là **nền trắng**; chữ trắng lên đó vô hình (lỗi đã gặp ở 1.3.447 màn thư viện giọng VieNeu và 1.3.572 các màn nguồn Legado). Từ 1.3.678 màu nhấn do người dùng chọn (`AppAccentColor`, áp bằng `.appAccentTint()`, mặc định Xanh ngọc); luật giữ nguyên vì nền nhấn đổi theo lựa chọn nên màu chữ trên nền nhấn phải do một chỗ quyết định (`AppFilledButtonStyle`, mặc định màu nhấn). Nút nền đặc dùng `.buttonStyle(.appFilled)` hoặc `.appFilled(<màu>)` (`AppFilledButtonStyle`); `.borderedProminent` chỉ khi kèm `.tint(<màu khác trắng>)`; chip đang chọn theo kiểu `ExtensionKindFilterBar` (chữ `.accentColor`, nền `Color.accentColor.opacity(0.18)`, viền `opacity(0.6)`). Hình vẽ (`.fill(Color.accentColor)`, vd thanh tua) không bị cấm.
*   **Ví dụ đúng**:
    ```swift
    Button("Đăng nhập", action: submit).buttonStyle(.appFilled)
    Button("Duyệt", action: approve).buttonStyle(.borderedProminent).tint(.purple)
    ```
*   **Ví dụ sai**:
    ```swift
    Text("Đăng nhập").foregroundColor(.white).background(Color.accentColor, in: Capsule())
    Button("Duyệt", action: approve).buttonStyle(.borderedProminent)
    ```
