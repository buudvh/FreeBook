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
