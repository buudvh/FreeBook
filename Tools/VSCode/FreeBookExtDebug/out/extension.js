"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.activate = activate;
exports.deactivate = deactivate;
const vscode = __importStar(require("vscode"));
const client_1 = require("./client");
const draft_1 = require("./draft");
const protocol_1 = require("./protocol");
const sidebarView_1 = require("./sidebarView");
/**
 * Client VS Code của FreeBook debug server kèm Sidebar UI & Quét thư mục Extension.
 */
let client;
let target;
let output;
let diagnostics;
let statusBar;
let sidebarProvider;
let appExtensions = [];
let workspaceExtensions = [];
let selectedWorkspaceExt;
let selectedAppExt;
let currentRunId;
let stagedRevisions = new Map();
let installedRevision;
const TARGET_KEY = 'freebook.extdebug.target';
function activate(context) {
    output = vscode.window.createOutputChannel('FreeBook ExtDebug');
    diagnostics = vscode.languages.createDiagnosticCollection('freebook-extdebug');
    statusBar = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Right, 100);
    statusBar.command = 'freebook.extdebug.openTrace';
    updateStatusBar('chưa kết nối');
    statusBar.show();
    const remembered = context.workspaceState.get(TARGET_KEY) ?? 'ws://192.168.88.146:17772';
    const initialState = {
        isConnected: false,
        targetAddress: remembered,
        appExtensions: [],
        workspaceExtensions: [],
        selectedEntrypoint: 'search',
        mode: 'draft',
        isRunning: false
    };
    sidebarProvider = new sidebarView_1.SidebarViewProvider(context.extensionUri, initialState, {
        onConnect: async (address) => {
            await connectWithAddress(address, context);
        },
        onDisconnect: async () => {
            await disconnect();
        },
        onBrowseFolder: async () => {
            await browseExtensionFolder();
        },
        onRefreshWorkspace: async () => {
            await refreshWorkspaceExtensions();
        },
        onSelectExtension: (selection) => {
            if (selection.type === 'workspace') {
                const found = workspaceExtensions.find((e) => e.folderUri.toString() === selection.folderUriStr || e.folderPath === selection.folderUriStr);
                if (found) {
                    selectedWorkspaceExt = found;
                    selectedAppExt = undefined;
                    updateStatusBar(`đã chọn ${found.packageId} [${found.folderName}]`);
                    syncSidebar({
                        selectedKey: 'ws:' + (found.folderUri ? (found.folderUri.path || found.folderUri.toString()) : found.folderPath),
                        selectedPackageId: found.packageId,
                        mode: 'draft'
                    });
                }
            }
            else {
                const found = appExtensions.find((e) => e.packageId === selection.packageId);
                if (found) {
                    selectedAppExt = found;
                    selectedWorkspaceExt = undefined;
                    updateStatusBar(`đã chọn ${found.packageId}`);
                    syncSidebar({
                        selectedKey: 'app:' + found.packageId,
                        selectedPackageId: found.packageId,
                        mode: 'installed'
                    });
                }
            }
        },
        onRun: async (entrypoint, mode, params) => {
            await startRun(entrypoint, mode, params);
        },
        onCancelRun: async () => {
            await cancelRun();
        },
        onStageDraft: async () => {
            await stageWorkspaceDraft();
        },
        onInstallDraft: async () => {
            await installStagedDraft();
        },
        onRollback: async () => {
            await rollbackInstalled();
        },
        onOpenTrace: () => {
            output.show(true);
        }
    });
    context.subscriptions.push(output, diagnostics, statusBar, vscode.window.registerWebviewViewProvider(sidebarView_1.SidebarViewProvider.viewType, sidebarProvider));
    context.subscriptions.push(vscode.commands.registerCommand('freebook.extdebug.connect', () => connect(context)), vscode.commands.registerCommand('freebook.extdebug.selectExtension', selectExtensionInteractive), vscode.commands.registerCommand('freebook.extdebug.browseFolder', browseExtensionFolder), vscode.commands.registerCommand('freebook.extdebug.refreshWorkspace', refreshWorkspaceExtensions), vscode.commands.registerCommand('freebook.extdebug.runCurrent', runCurrentDocument), vscode.commands.registerCommand('freebook.extdebug.runScript', () => runInteractive('installed')), vscode.commands.registerCommand('freebook.extdebug.runProfile', () => runInteractive('draft')), vscode.commands.registerCommand('freebook.extdebug.stageDraft', stageWorkspaceDraft), vscode.commands.registerCommand('freebook.extdebug.installDraft', installStagedDraft), vscode.commands.registerCommand('freebook.extdebug.rollback', rollbackInstalled), vscode.commands.registerCommand('freebook.extdebug.cancelRun', cancelRun), vscode.commands.registerCommand('freebook.extdebug.openTrace', () => output.show(true)));
    // Quét workspace khi kích hoạt
    refreshWorkspaceExtensions();
    // Watcher khi tạo/xoá plugin.json
    const watcher = vscode.workspace.createFileSystemWatcher('**/plugin.json');
    watcher.onDidCreate(() => refreshWorkspaceExtensions());
    watcher.onDidDelete(() => refreshWorkspaceExtensions());
    watcher.onDidChange(() => refreshWorkspaceExtensions());
    context.subscriptions.push(watcher);
    // Tự động nhận diện extension khi mở file
    context.subscriptions.push(vscode.window.onDidChangeActiveTextEditor((editor) => {
        if (editor && editor.document.languageId === 'javascript') {
            autoDetectExtensionFromDocument(editor.document);
        }
    }));
}
async function deactivate() {
    await disconnect();
}
// MARK: - Quét & Chọn Folder Extension
async function refreshWorkspaceExtensions() {
    try {
        workspaceExtensions = await (0, draft_1.discoverWorkspaceExtensions)();
        if (workspaceExtensions.length > 0 && !selectedWorkspaceExt && !selectedAppExt) {
            selectedWorkspaceExt = workspaceExtensions[0];
        }
        syncSidebar({
            workspaceExtensions,
            selectedKey: selectedWorkspaceExt
                ? 'ws:' + (selectedWorkspaceExt.folderUri ? (selectedWorkspaceExt.folderUri.path || selectedWorkspaceExt.folderUri.toString()) : selectedWorkspaceExt.folderPath)
                : undefined,
            selectedPackageId: getActivePackageId()
        });
    }
    catch (error) {
        log(`Lỗi quét workspace extensions: ${describe(error)}`);
    }
}
async function browseExtensionFolder() {
    const folders = await vscode.window.showOpenDialog({
        canSelectFiles: false,
        canSelectFolders: true,
        canSelectMany: false,
        title: 'Chọn thư mục Extension (chứa plugin.json)'
    });
    if (!folders || folders.length === 0) {
        return;
    }
    const folderUri = folders[0];
    const info = await (0, draft_1.readExtensionFromFolder)(folderUri);
    if (!info) {
        vscode.window.showErrorMessage(`Thư mục '${folderUri.fsPath}' không chứa plugin.json hợp lệ.`);
        return;
    }
    // Thêm vào danh sách nếu chưa có
    if (!workspaceExtensions.some((e) => e.folderUri.toString() === info.folderUri.toString())) {
        workspaceExtensions.unshift(info);
    }
    selectedWorkspaceExt = info;
    selectedAppExt = undefined;
    updateStatusBar(`đã chọn ${info.packageId} [${info.folderName}]`);
    syncSidebar({
        workspaceExtensions,
        selectedKey: 'ws:' + (info.folderUri ? (info.folderUri.path || info.folderUri.toString()) : info.folderPath),
        selectedPackageId: info.packageId,
        mode: 'draft'
    });
    vscode.window.showInformationMessage(`Đã chọn extension '${info.name}' (${info.packageId}) từ ${info.folderPath}`);
}
function autoDetectExtensionFromDocument(document) {
    const docPath = document.uri.fsPath;
    for (const ext of workspaceExtensions) {
        if (docPath.startsWith(ext.folderPath) || docPath.startsWith(ext.folderUri.fsPath)) {
            if (selectedWorkspaceExt?.folderUri.toString() !== ext.folderUri.toString()) {
                selectedWorkspaceExt = ext;
                selectedAppExt = undefined;
                updateStatusBar(`đã chọn ${ext.packageId} [${ext.folderName}]`);
                syncSidebar({
                    selectedKey: 'ws:' + (ext.folderUri ? (ext.folderUri.path || ext.folderUri.toString()) : ext.folderPath),
                    selectedPackageId: ext.packageId,
                    mode: 'draft'
                });
            }
            break;
        }
    }
}
function getActivePackageId() {
    return selectedWorkspaceExt?.packageId || selectedAppExt?.packageId;
}
/**
 * `packageId` **thật** mà app đang dùng cho lựa chọn hiện tại, hoặc `undefined` nếu app không có
 * extension nào khớp.
 *
 * Vì sao phải có bước này: id đọc từ `plugin.json` chỉ là phỏng đoán, còn app sinh id theo ba luật
 * khác nhau tuỳ đường cài (xem `slugPackageId`). Gửi id đoán sai thì **mọi** lệnh có `packageId`
 * (`run.start`, `draft.stage`, `draft.install`, `draft.rollback`) đều bị trả `UNKNOWN_EXTENSION`, kể
 * cả khi extension đó đang có trên app — đây là lỗi hay gặp nhất của phân hệ này.
 *
 * Thứ tự đối chiếu: id trùng khít → id trùng với slug của tên → slug tên trùng slug tên → tên rút gọn
 * trùng nhau. Chưa kết nối (danh sách app rỗng) thì giữ id đoán để hành vi offline không đổi.
 *
 * `allowNew: true` cho các lệnh **được phép** chạy với extension chưa có trên app — stage, install
 * (đường cài mới), và run với `sourceMode: 'draft'`. Khi đó không khớp là bình thường, id đoán được
 * dùng làm khoá staging và app tự resolve lại id thật từ `plugin.json` lúc cài.
 */
function resolvePackageId(options = {}) {
    if (selectedAppExt) {
        return selectedAppExt.packageId;
    }
    const ws = selectedWorkspaceExt;
    if (!ws) {
        return undefined;
    }
    if (appExtensions.length === 0) {
        return ws.packageId;
    }
    const match = findAppTwin(ws.packageId, ws.name);
    if (!match) {
        if (options.allowNew) {
            log(`packageId: '${ws.packageId}' chưa có trên app — sẽ đi đường cài mới`);
            return ws.packageId;
        }
        if (!options.quiet) {
            const known = appExtensions.map((e) => e.packageId).join(', ') || '(app chưa cài extension nào)';
            vscode.window.showErrorMessage(`App không có extension nào khớp '${ws.name}' (${ws.packageId}). ` +
                `Chạy bản đã cài cần extension có trên app; muốn thử bản nháp thì dùng Stage + Run Profile. ` +
                `App đang có: ${known}`);
        }
        return undefined;
    }
    if (match.packageId !== ws.packageId) {
        log(`packageId: '${ws.packageId}' (thư mục) → '${match.packageId}' (app)`);
    }
    return match.packageId;
}
function findAppTwin(packageId, name) {
    return (appExtensions.find((e) => e.packageId === packageId) ??
        appExtensions.find((e) => e.packageId === (0, draft_1.slugPackageId)(name)) ??
        appExtensions.find((e) => (0, draft_1.slugPackageId)(e.name) === (0, draft_1.slugPackageId)(name)) ??
        appExtensions.find((e) => (0, draft_1.compactName)(e.name) === (0, draft_1.compactName)(name)));
}
function getActiveFolderUri() {
    if (selectedWorkspaceExt) {
        return selectedWorkspaceExt.folderUri;
    }
    // Đã chọn extension từ danh sách của app: tìm thư mục nguồn cùng danh tính trong workspace. Mặc
    // định lấy `workspaceFolders[0]` là sai khi workspace không phải chính thư mục extension — stage sẽ
    // gói nhầm bộ nguồn.
    if (selectedAppExt) {
        const appExt = selectedAppExt;
        const twin = workspaceExtensions.find((e) => e.packageId === appExt.packageId ||
            (0, draft_1.slugPackageId)(e.name) === (0, draft_1.slugPackageId)(appExt.name) ||
            (0, draft_1.compactName)(e.name) === (0, draft_1.compactName)(appExt.name));
        if (twin) {
            return twin.folderUri;
        }
    }
    return vscode.workspace.workspaceFolders?.[0]?.uri;
}
// MARK: - Kết nối
async function connect(context) {
    if (!vscode.workspace.isTrusted) {
        vscode.window.showErrorMessage('FreeBook ExtDebug cần workspace tin cậy.');
        return;
    }
    const remembered = context.workspaceState.get(TARGET_KEY) ?? 'ws://192.168.88.146:17772';
    const raw = await vscode.window.showInputBox({
        title: 'Địa chỉ debug server hiện trên app',
        prompt: 'Dán chuỗi ws://ip:port trong Cài Đặt → Nhà Phát Triển → Debug Server (LAN)',
        value: remembered,
        ignoreFocusOut: true
    });
    if (!raw) {
        return;
    }
    await connectWithAddress(raw, context);
}
async function connectWithAddress(raw, context) {
    const parsed = (0, protocol_1.parseTarget)(raw);
    if (!parsed) {
        vscode.window.showErrorMessage('Địa chỉ không đúng dạng. Ví dụ: ws://192.168.88.146:17772');
        return;
    }
    target = parsed;
    const address = `ws://${parsed.host}:${parsed.port}`;
    await context.workspaceState.update(TARGET_KEY, address);
    client = new client_1.ExtDebugClient(handleEvent, onClosed);
    try {
        await client.connect(parsed);
        const hello = await client.request('hello', { clientName: clientName() });
        log(`hello: app ${hello.appVersion ?? '?'} · contract v${hello.contractVersion ?? '?'}`);
        updateStatusBar('đã kết nối');
        await client.subscribeEvents();
        await fetchAppExtensions();
        syncSidebar({
            isConnected: true,
            targetAddress: address,
            clientName: clientName(),
            appVersion: hello.appVersion
        });
        vscode.window.showInformationMessage(`FreeBook: Đã kết nối ${address}`);
    }
    catch (error) {
        updateStatusBar('lỗi kết nối');
        syncSidebar({ isConnected: false });
        vscode.window.showErrorMessage(`Không kết nối được: ${describe(error)}`);
    }
}
async function disconnect() {
    await client?.disconnect();
    client = undefined;
    target = undefined;
    updateStatusBar('chưa kết nối');
    syncSidebar({ isConnected: false });
}
function clientName() {
    const folder = vscode.workspace.workspaceFolders?.[0]?.name ?? 'workspace';
    return `VS Code · ${folder}`;
}
function onClosed(reason) {
    updateStatusBar('mất kết nối');
    log(`kết nối đóng: ${reason}`);
    currentRunId = undefined;
    syncSidebar({ isConnected: false, isRunning: false, currentRunId: undefined });
}
// MARK: - App Extensions & Interactive Pick
async function fetchAppExtensions() {
    if (!client?.isConnected) {
        return;
    }
    try {
        const payload = await client.request('extensions.list');
        appExtensions = payload.extensions ?? [];
        syncSidebar({
            appExtensions,
            selectedPackageId: getActivePackageId()
        });
    }
    catch (error) {
        log(`lỗi fetch app extensions: ${describe(error)}`);
    }
}
async function selectExtensionInteractive() {
    await refreshWorkspaceExtensions();
    if (client?.isConnected) {
        await fetchAppExtensions();
    }
    const items = [];
    for (const ext of workspaceExtensions) {
        items.push({
            label: `$(folder) ${ext.name}`,
            description: `${ext.packageId} · v${ext.version}`,
            detail: `Thư mục: ${ext.folderPath} · scripts: ${ext.scripts.join(', ')}`,
            extType: 'workspace',
            pkgId: ext.packageId,
            folderUri: ext.folderUri
        });
    }
    for (const ext of appExtensions) {
        items.push({
            label: `$(device-mobile) ${ext.name} (Trên App)`,
            description: `${ext.packageId} · v${ext.version}`,
            detail: `Đã cài trên app · scripts: ${ext.scripts.join(', ')}`,
            extType: 'app',
            pkgId: ext.packageId
        });
    }
    if (items.length === 0) {
        vscode.window.showWarningMessage('Không tìm thấy extension nào trong thư mục làm việc hoặc trên app.');
        return;
    }
    const picked = await vscode.window.showQuickPick(items, { title: 'Chọn extension để debug' });
    if (!picked) {
        return;
    }
    if (picked.extType === 'workspace') {
        const found = workspaceExtensions.find((e) => e.packageId === picked.pkgId && e.folderUri === picked.folderUri);
        if (found) {
            selectedWorkspaceExt = found;
            selectedAppExt = undefined;
            updateStatusBar(`đã chọn ${found.packageId} [${found.folderName}]`);
            syncSidebar({
                selectedKey: 'ws:' + (found.folderUri ? (found.folderUri.path || found.folderUri.toString()) : found.folderPath),
                selectedPackageId: found.packageId,
                mode: 'draft'
            });
        }
    }
    else {
        const found = appExtensions.find((e) => e.packageId === picked.pkgId);
        if (found) {
            selectedAppExt = found;
            selectedWorkspaceExt = undefined;
            updateStatusBar(`đã chọn ${found.packageId}`);
            syncSidebar({
                selectedKey: 'app:' + found.packageId,
                selectedPackageId: found.packageId,
                mode: 'installed'
            });
        }
    }
}
// MARK: - Execution
/** Sáu entrypoint chuẩn mà `ExtensionDebugCommandRouter.entrypoint(from:)` nhận; còn lại là `custom`. */
const STANDARD_ENTRYPOINTS = ['search', 'detail', 'toc', 'chap', 'genre', 'home'];
function defaultPage() {
    return vscode.workspace.getConfiguration('freebook.extdebug').get('defaultPage', 1);
}
/**
 * Hỏi tham số **bắt buộc** của entrypoint. Thiếu là server trả `UNKNOWN_ENTRYPOINT` ngay lập tức:
 * `search` cần `keyword`, `detail`/`toc`/`chap` cần `url`, `custom` cần `scriptFileName`; `genre`/`home`
 * không có tham số nào.
 *
 * Trả `undefined` khi người dùng bấm Esc ở một ô bắt buộc — người gọi phải dừng, không được gửi run
 * thiếu tham số.
 */
async function collectEntrypointParams(entrypoint, title) {
    const params = {};
    if (entrypoint === 'search') {
        const keyword = await vscode.window.showInputBox({ title: `${title} · keyword` });
        if (keyword === undefined) {
            return undefined;
        }
        params.keyword = keyword;
        params.page = String(defaultPage());
    }
    else if (['detail', 'toc', 'chap'].includes(entrypoint)) {
        const url = await vscode.window.showInputBox({ title: `${title} · url` });
        if (!url) {
            return undefined;
        }
        params.url = url;
    }
    else if (entrypoint === 'custom') {
        const fileName = await vscode.window.showInputBox({ title: `${title} · tên file script (vd: list.js)` });
        if (!fileName) {
            return undefined;
        }
        const input = await vscode.window.showInputBox({ title: `${title} · input (dùng {0} cho số trang)` });
        params.scriptFileName = fileName;
        params.input = input ?? '';
        params.page = String(defaultPage());
    }
    return params;
}
async function runCurrentDocument() {
    if (!requireClient() || !requireSelection()) {
        return;
    }
    const document = vscode.window.activeTextEditor?.document;
    if (!document || document.languageId !== 'javascript') {
        vscode.window.showWarningMessage('Hãy mở một file JavaScript của extension.');
        return;
    }
    const fileName = document.fileName.split(/[\\/]/).pop() ?? '';
    const key = fileName.replace(/\.js$/, '');
    const mode = selectedWorkspaceExt ? 'draft' : 'installed';
    // Tên file không nằm trong sáu entrypoint chuẩn ⇒ chạy dạng `custom` với đúng tên file. Cố ý **không**
    // so với khoá `script` của `plugin.json` như bản trước: khoá ở đó là tên script của extension, không
    // phải entrypoint của server — `list` khai trong `script` vẫn phải đi đường `custom`.
    if (!STANDARD_ENTRYPOINTS.includes(key)) {
        const input = await vscode.window.showInputBox({ title: `${fileName} · input (dùng {0} cho số trang)` });
        await startRun('custom', mode, {
            scriptFileName: fileName,
            input: input ?? '',
            page: String(defaultPage())
        });
        return;
    }
    // `search`/`detail`/`toc`/`chap` bắt buộc có tham số; bản trước gửi run trắng nên luôn nhận
    // `UNKNOWN_ENTRYPOINT` và chỉ `genre`/`home` chạy được.
    const params = await collectEntrypointParams(key, fileName);
    if (!params) {
        return;
    }
    await startRun(key, mode, params);
}
async function runInteractive(mode) {
    if (!requireClient() || !requireSelection()) {
        return;
    }
    const pkgId = resolvePackageId({ allowNew: mode === 'draft' });
    if (!pkgId) {
        return;
    }
    if (mode === 'draft' && !stagedRevisions.get(pkgId)) {
        vscode.window.showWarningMessage('Chưa stage bản nháp nào. Chạy “Stage Workspace Draft” trước.');
        return;
    }
    const entrypoint = await vscode.window.showQuickPick([...STANDARD_ENTRYPOINTS, 'custom'], { title: `Entrypoint (${mode})` });
    if (!entrypoint) {
        return;
    }
    const params = await collectEntrypointParams(entrypoint, `Entrypoint ${entrypoint} (${mode})`);
    if (!params) {
        return;
    }
    await startRun(entrypoint, mode, params);
}
async function startRun(entrypoint, mode, params = {}) {
    if (!requireClient() || !requireSelection()) {
        return;
    }
    const pkgId = resolvePackageId({ allowNew: mode === 'draft' });
    if (!pkgId) {
        syncSidebar({ isRunning: false, currentRunId: undefined });
        return;
    }
    const payload = {
        packageId: pkgId,
        entrypoint,
        sourceMode: mode
    };
    if (mode === 'draft') {
        const rev = stagedRevisions.get(pkgId);
        if (!rev) {
            vscode.window.showWarningMessage(`Chưa stage bản nháp nào cho '${pkgId}'. Hãy bấm 'Stage Nháp' trước.`);
            return;
        }
        payload.sourceRevision = rev;
    }
    if (params.keyword !== undefined)
        payload.keyword = params.keyword;
    if (params.url !== undefined)
        payload.url = params.url;
    if (params.page !== undefined)
        payload.page = parseInt(params.page, 10) || 1;
    if (params.scriptFileName !== undefined)
        payload.scriptFileName = params.scriptFileName;
    if (params.input !== undefined)
        payload.input = params.input;
    diagnostics.clear();
    output.show(true);
    try {
        syncSidebar({ isRunning: true });
        const reply = await client.request('run.start', payload);
        currentRunId = reply.runId;
        updateStatusBar(`đang chạy ${entrypoint}`);
        log(`--- run ${currentRunId} · ${entrypoint} · ${mode} ---`);
        syncSidebar({ isRunning: true, currentRunId });
    }
    catch (error) {
        syncSidebar({ isRunning: false, currentRunId: undefined });
        vscode.window.showErrorMessage(`run.start thất bại: ${describe(error)}`);
    }
}
async function cancelRun() {
    if (!requireClient() || !currentRunId) {
        return;
    }
    await client.request('run.cancel', { runId: currentRunId });
    log(`đã yêu cầu huỷ run ${currentRunId}`);
    syncSidebar({ isRunning: false, currentRunId: undefined });
}
// MARK: - Draft & Install
async function stageWorkspaceDraft() {
    if (!requireClient() || !requireSelection()) {
        return;
    }
    const folderUri = getActiveFolderUri();
    if (!folderUri) {
        vscode.window.showErrorMessage('Không tìm thấy thư mục extension hợp lệ.');
        return;
    }
    const pkgId = resolvePackageId({ allowNew: true });
    if (!pkgId) {
        return;
    }
    await vscode.window.withProgress({ location: vscode.ProgressLocation.Notification, title: `Stage bản nháp [${pkgId}] lên app` }, async (progress) => {
        try {
            const bundle = await (0, draft_1.buildDraftBundle)(folderUri, pkgId);
            progress.report({ message: `${bundle.manifest.entries.length} file` });
            const revision = await (0, draft_1.stageDraft)(client, bundle, (message) => log(`draft: ${message}`));
            stagedRevisions.set(pkgId, revision);
            syncSidebar({ stagedRevision: revision });
            vscode.window.showInformationMessage(`Bản nháp ${revision} của '${pkgId}' đã được app validate.`);
        }
        catch (error) {
            vscode.window.showErrorMessage(`Stage thất bại: ${describe(error)}`);
        }
    });
}
async function installStagedDraft() {
    if (!requireClient() || !requireSelection()) {
        return;
    }
    const pkgId = resolvePackageId({ allowNew: true });
    if (!pkgId) {
        return;
    }
    const revision = stagedRevisions.get(pkgId);
    if (!revision) {
        vscode.window.showWarningMessage(`Chưa stage bản nháp nào cho '${pkgId}'.`);
        return;
    }
    const isNewInstall = appExtensions.length > 0 && !findAppTwin(pkgId, selectedWorkspaceExt?.name ?? pkgId);
    log(isNewInstall
        ? 'draft.install (cài mới): chờ bạn xác nhận trên thiết bị…'
        : 'draft.install: chờ bạn xác nhận trên thiết bị…');
    try {
        const reply = await client.request('draft.install', { packageId: pkgId, sourceRevision: revision }, 10 * 60 * 1000);
        installedRevision = revision;
        syncSidebar({ installedRevision: revision });
        // App trả về packageId **thật** nó đã dùng (nó tự resolve lại từ `plugin.json`), nên nạp lại danh
        // sách để lần chạy sau ghép đúng extension — nhất là sau một lượt cài mới.
        if (reply.packageId && reply.packageId !== pkgId) {
            log(`app dùng packageId '${reply.packageId}' cho bản vừa cài`);
            stagedRevisions.set(reply.packageId, revision);
        }
        await fetchAppExtensions();
        vscode.window.showInformationMessage(reply.message ?? `Đã cài bản nháp cho '${pkgId}'.`);
    }
    catch (error) {
        vscode.window.showErrorMessage(`draft.install thất bại: ${describe(error)}`);
    }
}
async function rollbackInstalled() {
    if (!requireClient() || !requireSelection()) {
        return;
    }
    const pkgId = resolvePackageId();
    if (!pkgId) {
        return;
    }
    log('draft.rollback: chờ bạn xác nhận trên thiết bị…');
    try {
        await client.request('draft.rollback', { packageId: pkgId }, 10 * 60 * 1000);
        installedRevision = undefined;
        syncSidebar({ installedRevision: undefined });
        vscode.window.showInformationMessage(`Đã rollback '${pkgId}' về bản trước lần cài gần nhất.`);
    }
    catch (error) {
        vscode.window.showErrorMessage(`draft.rollback thất bại: ${describe(error)}`);
    }
}
// MARK: - Trace & Events
function handleEvent(event) {
    const location = event.location ? ` ${event.location.script}:${event.location.line ?? '?'}` : '';
    const details = Object.entries(event.details)
        .sort(([a], [b]) => a.localeCompare(b))
        .map(([key, value]) => `${key}=${value}`)
        .join(' ');
    if (event.category === 'responseValidated') {
        let formatted = event.message;
        try {
            const parsed = JSON.parse(event.message);
            formatted = JSON.stringify(parsed, null, 2);
        }
        catch { }
        log(`✅ [Response.success]${details ? ' (' + details + ')' : ''}:\n${formatted}`);
    }
    else if (event.category === 'responseError') {
        log(`❌ [Response.error]${details ? ' (' + details + ')' : ''}: ${event.message}`);
    }
    else {
        log(`[${event.category}]${location} ${event.message}${details ? '  ' + details : ''}`);
    }
    sidebarProvider?.appendTraceEvent(event);
    if (event.category === 'runFinished' ||
        event.category === 'cancelled' ||
        event.category === 'compileFailed' ||
        event.category === 'responseValidated' ||
        event.category === 'responseError') {
        syncSidebar({ isRunning: false, currentRunId: undefined });
        updateStatusBar('đã kết nối');
    }
    if (event.level !== 'error' || !event.location) {
        return;
    }
    applyDiagnostic(event);
}
function applyDiagnostic(event) {
    const folder = getActiveFolderUri();
    if (!folder || !event.location) {
        return;
    }
    const pkgId = resolvePackageId({ quiet: true, allowNew: true });
    const staged = pkgId ? stagedRevisions.get(pkgId) : undefined;
    const knownRevisions = [staged, installedRevision].filter(Boolean);
    if (knownRevisions.length > 0 && !knownRevisions.includes(event.sourceRevision)) {
        log(`  (stale) revision ${event.sourceRevision} không khớp bản đang mở — không gắn diagnostic`);
        return;
    }
    const uri = vscode.Uri.joinPath(folder, event.location.script);
    const line = Math.max(0, (event.location.line ?? 1) - 1);
    const column = Math.max(0, (event.location.column ?? 1) - 1);
    const range = new vscode.Range(line, column, line, column + 1);
    const diagnostic = new vscode.Diagnostic(range, event.message, vscode.DiagnosticSeverity.Error);
    diagnostic.source = 'FreeBook';
    diagnostic.code = event.category;
    const existing = diagnostics.get(uri) ?? [];
    diagnostics.set(uri, [...existing, diagnostic]);
}
// MARK: - Helpers
function requireClient() {
    if (!client?.isConnected || !target) {
        vscode.window.showWarningMessage('Chưa kết nối. Bấm Kết Nối trong Sidebar hoặc chạy “FreeBook: Connect to App”.');
        return false;
    }
    return true;
}
function requireSelection() {
    if (!selectedWorkspaceExt && !selectedAppExt) {
        vscode.window.showWarningMessage('Chưa chọn extension. Chọn trong Sidebar hoặc chạy “FreeBook: Select Extension”.');
        return false;
    }
    return true;
}
function updateStatusBar(state) {
    statusBar.text = `$(ladybug) FreeBook: ${state}`;
    statusBar.tooltip = 'FreeBook Extension Debug — bấm để mở trace';
}
function syncSidebar(partial = {}) {
    sidebarProvider?.updateState({
        isConnected: client?.isConnected ?? false,
        targetAddress: target ? `ws://${target.host}:${target.port}` : undefined,
        appExtensions,
        workspaceExtensions,
        selectedPackageId: getActivePackageId(),
        isRunning: Boolean(currentRunId),
        currentRunId,
        ...partial
    });
}
function log(message) {
    const stamp = new Date().toISOString().slice(11, 23);
    output.appendLine(`[${stamp}] ${message}`);
}
function describe(error) {
    return error instanceof Error ? error.message : String(error);
}
//# sourceMappingURL=extension.js.map