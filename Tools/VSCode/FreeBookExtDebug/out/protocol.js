"use strict";
/**
 * Mirror TypeScript của contract `freebook-extdebug.v1`.
 *
 * Nguồn sự thật là Swift: `Sources/Services/Extensions/Debug/Server/ExtensionDebugProtocol.swift` và
 * `.../ExtensionDebugEvent.swift`. Sửa một bên phải sửa bên kia cùng lượt — app là thẩm quyền cuối
 * cùng về manifest, entrypoint và contract; file này chỉ để có kiểu lúc gõ.
 */
Object.defineProperty(exports, "__esModule", { value: true });
exports.PROTOCOL_VERSION = exports.SUBPROTOCOL = void 0;
exports.parseTarget = parseTarget;
exports.SUBPROTOCOL = 'freebook-extdebug.v1';
exports.PROTOCOL_VERSION = 1;
/**
 * Nhận cả ba dạng người dùng có thể dán:
 * - `ws://192.168.1.5:17772`
 * - `192.168.1.5:17772`
 * - `freebook-extdebug://pair?host=…&port=…` (dạng cũ; token nếu có sẽ bị bỏ qua)
 */
function parseTarget(raw) {
    const text = raw.trim();
    if (!text) {
        return null;
    }
    if (text.startsWith('freebook-extdebug:')) {
        try {
            const url = new URL(text);
            const host = url.searchParams.get('host') ?? '';
            const port = Number(url.searchParams.get('port') ?? '0');
            return host && port ? { host, port } : null;
        }
        catch {
            return null;
        }
    }
    const withScheme = text.includes('://') ? text : `ws://${text}`;
    try {
        const url = new URL(withScheme);
        const port = Number(url.port);
        return url.hostname && port ? { host: url.hostname, port } : null;
    }
    catch {
        return null;
    }
}
//# sourceMappingURL=protocol.js.map