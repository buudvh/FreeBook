"use strict";
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
Object.defineProperty(exports, "__esModule", { value: true });
exports.ExtDebugClient = void 0;
const ws_1 = __importDefault(require("ws"));
const crypto_1 = require("crypto");
const protocol_1 = require("./protocol");
/**
 * Client WebSocket của debug server trên app.
 *
 * Một kết nối, một request-in-flight-map. Mọi lệnh đều `request()` (chờ `reply`/`error`); event của
 * server (`type: 'event'`) đi qua callback riêng vì nó không thuộc request nào.
 *
 * Không có bước ghép nối: server bật là nối được bằng `ws://host:port`.
 */
class ExtDebugClient {
    onEvent;
    onClosed;
    socket;
    pending = new Map();
    subscriptionId;
    constructor(onEvent, onClosed) {
        this.onEvent = onEvent;
        this.onClosed = onClosed;
    }
    get isConnected() {
        return this.socket?.readyState === ws_1.default.OPEN;
    }
    async connect(target, timeoutMs = 8000) {
        await this.disconnect();
        const url = `ws://${target.host}:${target.port}`;
        const socket = new ws_1.default(url, { handshakeTimeout: timeoutMs });
        this.socket = socket;
        await new Promise((resolve, reject) => {
            const timer = setTimeout(() => reject(new Error(`Hết ${timeoutMs} ms mà không kết nối được ${url}`)), timeoutMs);
            socket.once('open', () => {
                clearTimeout(timer);
                resolve();
            });
            socket.once('error', (error) => {
                clearTimeout(timer);
                reject(error);
            });
        });
        socket.on('message', (data) => this.handleMessage(data.toString()));
        socket.on('close', () => {
            this.failAllPending(new Error('Kết nối đã đóng'));
            this.socket = undefined;
            this.onClosed('Kết nối đã đóng');
        });
    }
    async disconnect() {
        const socket = this.socket;
        this.socket = undefined;
        this.failAllPending(new Error('Đã ngắt kết nối'));
        if (!socket) {
            return;
        }
        await new Promise((resolve) => {
            socket.once('close', () => resolve());
            socket.close();
            setTimeout(resolve, 1000);
        });
    }
    /** Gửi lệnh và chờ `reply`. `error` từ server thành `Error` có `code` ở đầu message. */
    request(type, payload = {}, timeoutMs = 30000) {
        const socket = this.socket;
        if (!socket || socket.readyState !== ws_1.default.OPEN) {
            return Promise.reject(new Error('Chưa kết nối tới app'));
        }
        const requestId = (0, crypto_1.randomUUID)();
        const envelope = { version: protocol_1.PROTOCOL_VERSION, requestId, type, payload };
        return new Promise((resolve, reject) => {
            const timer = setTimeout(() => {
                this.pending.delete(requestId);
                reject(new Error(`Lệnh '${type}' không có phản hồi sau ${timeoutMs} ms`));
            }, timeoutMs);
            this.pending.set(requestId, {
                resolve: (value) => {
                    clearTimeout(timer);
                    resolve(value);
                },
                reject: (error) => {
                    clearTimeout(timer);
                    reject(error);
                }
            });
            socket.send(JSON.stringify(envelope));
        });
    }
    /**
     * Một subscription duy nhất cho cả phiên; server phát mọi run và client tự lọc theo `runId`.
     * `draft.install`/`draft.rollback` chờ người dùng bấm trên thiết bị nên timeout của chúng phải dài.
     */
    async subscribeEvents() {
        const payload = await this.request('events.subscribe');
        this.subscriptionId = payload.message ?? 'events';
    }
    get currentSubscriptionId() {
        return this.subscriptionId;
    }
    handleMessage(raw) {
        let envelope;
        try {
            envelope = JSON.parse(raw);
        }
        catch {
            return;
        }
        if (envelope.type === 'event') {
            for (const event of envelope.payload?.events ?? []) {
                this.onEvent(event);
            }
            return;
        }
        const waiter = this.pending.get(envelope.requestId);
        if (!waiter) {
            return;
        }
        this.pending.delete(envelope.requestId);
        if (envelope.type === 'error') {
            const code = envelope.payload?.code ?? 'INTERNAL_ERROR';
            const detail = envelope.payload?.issues?.join('\n') ?? envelope.payload?.message ?? 'Lỗi không rõ';
            waiter.reject(new Error(`[${code}] ${detail}`));
            return;
        }
        waiter.resolve(envelope.payload ?? {});
    }
    failAllPending(error) {
        for (const waiter of this.pending.values()) {
            waiter.reject(error);
        }
        this.pending.clear();
    }
}
exports.ExtDebugClient = ExtDebugClient;
//# sourceMappingURL=client.js.map