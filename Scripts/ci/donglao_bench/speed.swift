import AVFoundation
// Tăng tốc 1,25× giữ cao độ bằng các thuật toán có sẵn của Apple (dựng ngoại tuyến).
let args = CommandLine.arguments, src = URL(fileURLWithPath: args[1]), out = args[2], rate = 1.25
func write(_ s: [Float], _ name: String, _ sr: Double, _ cpu: Double) {
    let f = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sr, channels: 1, interleaved: false)!
    let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(s.count))!; b.frameLength = b.frameCapacity
    s.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: s.count) }
    let o = try! AVAudioFile(forWriting: URL(fileURLWithPath: "\(out)-\(name).wav"), settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: sr, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false])
    try! o.write(from: b); print(name, String(format: "%.2f s, CPU %.0f ms", Double(s.count) / sr, cpu * 1000))
}
func cpu() -> Double { Double(clock()) / Double(CLOCKS_PER_SEC) }
let file = try! AVAudioFile(forReading: src), sr = file.processingFormat.sampleRate, length = file.length
for overlap: Float in [8, 16, 32] {
    let c = cpu(), e = AVAudioEngine(), p = AVAudioPlayerNode(), t = AVAudioUnitTimePitch(); t.rate = Float(rate); t.overlap = overlap
    e.attach(p); e.attach(t); e.connect(p, to: t, format: file.processingFormat); e.connect(t, to: e.mainMixerNode, format: file.processingFormat)
    try! e.enableManualRenderingMode(.offline, format: file.processingFormat, maximumFrameCount: 4096); try! e.start()
    p.scheduleFile(try! AVAudioFile(forReading: src), at: nil); p.play()
    var s: [Float] = []; let b = AVAudioPCMBuffer(pcmFormat: e.manualRenderingFormat, frameCapacity: 4096)!, want = Int(Double(length) / rate)
    while s.count < want { guard try! e.renderOffline(min(4096, AVAudioFrameCount(want - s.count)), to: b) == .success else { break }; s += UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength)) }
    e.stop(); write(s, "timepitch-ov\(Int(overlap))", sr, cpu() - c)
}
func item(_ name: String, _ alg: AVAudioTimePitchAlgorithm) async throws {
    let c = cpu(), a = AVURLAsset(url: src), comp = AVMutableComposition(), d = try await a.load(.duration), tr = try await a.loadTracks(withMediaType: .audio)[0]
    let t = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: 1)!; try t.insertTimeRange(CMTimeRange(start: .zero, duration: d), of: tr, at: .zero)
    comp.scaleTimeRange(CMTimeRange(start: .zero, duration: d), toDuration: CMTimeMultiplyByFloat64(d, multiplier: 1 / rate))
    let r = try AVAssetReader(asset: comp), o = AVAssetReaderAudioMixOutput(audioTracks: [t], audioSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: sr, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false])
    o.audioTimePitchAlgorithm = alg; r.add(o); r.startReading(); var s: [Float] = []
    while let b = o.copyNextSampleBuffer(), let k = CMSampleBufferGetDataBuffer(b) { let n = CMBlockBufferGetDataLength(k); var x = [Float](repeating: 0, count: n / 4); CMBlockBufferCopyDataBytes(k, atOffset: 0, dataLength: n, destination: &x); s += x }
    write(s, name, sr, cpu() - c)
}
try await item("spectral", .spectral); try await item("timedomain", .timeDomain)
// AudioQueue là tầng AVAudioPlayer dùng để phát: hỏi thuật toán mặc định rồi dựng ngoại tuyến từng loại.
import AudioToolbox
func queue(_ name: String, _ alg: UInt32?) {
    let c = cpu(), f = try! AVAudioFile(forReading: src), n = Int(f.length), b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(n))!
    try! f.read(into: b); let x = Array(UnsafeBufferPointer(start: b.floatChannelData![0], count: n))
    var d = AudioStreamBasicDescription(mSampleRate: sr, mFormatID: kAudioFormatLinearPCM, mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked, mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 1, mBitsPerChannel: 32, mReserved: 0)
    var q: AudioQueueRef?; var st = AudioQueueNewOutput(&d, { _, _, _ in }, nil, nil, nil, 0, &q); guard st == 0, let q else { print(name, "new", st); return }
    var on: UInt32 = 1; st = AudioQueueSetProperty(q, kAudioQueueProperty_EnableTimePitch, &on, 4); if st != 0 { print(name, "enable", st) }
    var cur: UInt32 = 0, sz: UInt32 = 4; st = AudioQueueGetProperty(q, kAudioQueueProperty_TimePitchAlgorithm, &cur, &sz)
    print(name, "thuật toán mặc định:", st, String(bytes: (0..<4).map { UInt8(truncatingIfNeeded: cur >> (24 - 8 * $0)) }, encoding: .ascii) ?? "\(cur)")
    if var a = alg { st = AudioQueueSetProperty(q, kAudioQueueProperty_TimePitchAlgorithm, &a, 4); if st != 0 { print(name, "alg", st) } }
    var layout = AudioChannelLayout(); layout.mChannelLayoutTag = kAudioChannelLayoutTag_Mono
    st = AudioQueueSetOfflineRenderFormat(q, &d, &layout); if st != 0 { print(name, "offline", st) }
    st = AudioQueueSetParameter(q, kAudioQueueParam_PlayRate, Float32(rate)); if st != 0 { print(name, "rate", st) }
    var ib: AudioQueueBufferRef?; AudioQueueAllocateBuffer(q, UInt32(n * 4), &ib); ib!.pointee.mAudioDataByteSize = UInt32(n * 4)
    x.withUnsafeBytes { ib!.pointee.mAudioData.copyMemory(from: $0.baseAddress!, byteCount: n * 4) }; AudioQueueEnqueueBuffer(q, ib!, 0, nil)
    st = AudioQueueStart(q, nil); if st != 0 { print(name, "start", st) }
    var ob: AudioQueueBufferRef?; AudioQueueAllocateBuffer(q, 4096 * 4, &ob); var ts = AudioTimeStamp(); ts.mFlags = .sampleTimeValid; ts.mSampleTime = 0; var s: [Float] = []
    AudioQueueOfflineRender(q, &ts, ob!, 0); let want = Int(Double(n) / rate); var idle = 0
    while s.count < want && idle < 50 { st = AudioQueueOfflineRender(q, &ts, ob!, 4096); if st != 0 { print(name, "render", st); break }
        let k = Int(ob!.pointee.mAudioDataByteSize) / 4; idle = k == 0 ? idle + 1 : 0; s += UnsafeBufferPointer(start: ob!.pointee.mAudioData.assumingMemoryBound(to: Float.self), count: k); ts.mSampleTime += Double(k) }
    AudioQueueDispose(q, true); if !s.isEmpty { write(s, name, sr, cpu() - c) }
}
queue("aq-macdinh", nil); queue("aq-spectral", kAudioQueueTimePitchAlgorithm_Spectral); queue("aq-timedomain", kAudioQueueTimePitchAlgorithm_TimeDomain)
