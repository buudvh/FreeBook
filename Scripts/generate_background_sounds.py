#!/usr/bin/env python3
"""Tạo bốn tiếng nền của "Nhạc nền" TTS (mưa, sóng, lửa trại, gió rừng) vào Sources/Resources/BackgroundSounds/.

Tiếng tổng hợp từ nhiễu ngẫu nhiên có hạt giống cố định, không lấy mẫu của ai. Mọi thành phần đều tuần hoàn theo đúng độ
dài file (lọc trong miền tần số, sự kiện vòng qua cuối file) nên lặp lại không nghe ra chỗ nối. Cần numpy và ffmpeg.
"""

import struct
import subprocess
from pathlib import Path

import numpy as np

RATE = 32000
SECONDS = 32
# IMA4 đóng gói 64 mẫu một: độ dài phải chia hết, không thì cuối file có đoạn lặng và chỗ lặp bị hở.
PACKET_FRAMES = 64
PACKET_BYTES = 68
COUNT = RATE * SECONDS // PACKET_FRAMES * PACKET_FRAMES
OUTPUT = Path(__file__).resolve().parent.parent / "Sources" / "Resources" / "BackgroundSounds"
TIME = np.arange(COUNT) / RATE
FREQS = np.fft.rfftfreq(COUNT, 1 / RATE)


def noise(rng, curve):
    """Nhiễu tuần hoàn có phổ biên độ `curve(f)`, chuẩn hoá về độ lệch chuẩn 1."""
    phases = np.exp(2j * np.pi * rng.random(FREQS.size))
    spectrum = phases * curve(np.maximum(FREQS, 1.0)) * (FREQS > 20)
    signal = np.fft.irfft(spectrum, COUNT)
    return signal / signal.std()


def band(low, high, slope=0.0):
    """Dải thông mềm quanh [low, high], nghiêng thêm `slope` (âm = ấm hơn)."""
    return lambda f: (f / 1000) ** slope / np.sqrt(1 + (low / f) ** 6) / np.sqrt(1 + (f / high) ** 6)


def drift(rng, slowest, fastest):
    """Đường biến thiên chậm 0…1, chỉ gồm các chu kỳ chẵn trong file nên cũng tuần hoàn."""
    total = np.zeros(COUNT)
    for cycles in range(slowest, fastest + 1):
        total += rng.normal() * np.sin(2 * np.pi * (cycles * TIME / SECONDS + rng.random())) / np.sqrt(cycles)
    return (total - total.min()) / np.ptp(total)


def scatter(rng, count, make):
    """Rải `count` tiếng ngắn khắp file; tiếng tràn cuối file vòng về đầu."""
    track = np.zeros(COUNT)
    for _ in range(count):
        grain = make(rng)
        positions = (rng.integers(COUNT) + np.arange(grain.size)) % COUNT
        track[positions] += grain
    return track


def drop(rng):
    length = int(RATE * rng.uniform(0.004, 0.02))
    t = np.arange(length) / RATE
    pitch = rng.uniform(1200, 5200)
    return np.sin(2 * np.pi * pitch * t) * np.exp(-t * rng.uniform(250, 700)) * rng.exponential(0.5)


def crackle(rng):
    length = int(RATE * rng.uniform(0.002, 0.012))
    envelope = np.exp(-np.arange(length) / RATE * rng.uniform(400, 1400))
    return rng.normal(size=length) * envelope * min(rng.exponential(0.8), 4)


def pop(rng):
    length = int(RATE * rng.uniform(0.02, 0.05))
    t = np.arange(length) / RATE
    body = np.sin(2 * np.pi * rng.uniform(180, 520) * t) + 0.6 * rng.normal(size=length)
    return body * np.exp(-t * rng.uniform(90, 180)) * rng.uniform(0.8, 2.2)


def rain(rng):
    shared = noise(rng, band(250, 5000, -0.35))
    def side():
        hiss = 0.6 * shared + 0.8 * noise(rng, band(500, 9000, -0.25))
        return hiss * (0.85 + 0.15 * drift(rng, 1, 5)) + 0.9 * scatter(rng, 9000, drop)
    return side(), side()


def waves(rng):
    # Bốn con sóng mỗi vòng, mỗi con dâng nhanh rồi rút chậm.
    swell = np.zeros(COUNT)
    for index in range(4):
        start = (index + rng.uniform(-0.12, 0.12)) * SECONDS / 4
        phase = (TIME - start) % SECONDS
        rise, fall = rng.uniform(2.2, 3.0), rng.uniform(1.8, 2.5)
        shape = np.where(phase < rise, np.sin(np.pi / 2 * phase / rise) ** 2, np.exp(-(phase - rise) / fall))
        swell = np.maximum(swell, shape * rng.uniform(0.8, 1.0))
    # Làm mượt chỗ hai con sóng gặp nhau và chỗ vòng cuối file.
    kernel = np.exp(-0.5 * (np.fft.rfftfreq(COUNT, 1 / RATE) / 1.2) ** 2)
    swell = np.clip(np.fft.irfft(np.fft.rfft(swell) * kernel, COUNT), 0, None)
    rumble = noise(rng, band(40, 320, -0.8))
    def side():
        foam = noise(rng, band(500, 6500, -0.45))
        body = noise(rng, band(120, 1300, -0.6))
        return (0.10 + 0.35 * swell) * rumble + (0.12 + 0.9 * swell) * body + (0.05 + 0.75 * swell ** 2) * foam
    return side(), side()


def fire(rng):
    roar = noise(rng, band(60, 420, -0.7)) * (0.55 + 0.45 * drift(rng, 3, 40))
    pops = scatter(rng, 34, pop)
    def side():
        air = noise(rng, band(400, 3000, -0.6)) * (0.5 + 0.5 * drift(rng, 3, 30))
        return 0.55 * roar + 0.18 * air + 1.1 * scatter(rng, 420, crackle) + 1.0 * pops
    return side(), side()


def wind(rng):
    gust = drift(rng, 1, 7)
    low = noise(rng, band(80, 500, -0.8))
    def side():
        leaves = noise(rng, band(1500, 7000, -0.4)) * (0.3 + 0.7 * drift(rng, 8, 60))
        howl = noise(rng, band(350, 900, -0.3))
        return (0.35 + 0.65 * gust) * low + (0.08 + 0.5 * gust ** 2) * howl + (0.08 + 0.45 * gust) * leaves
    return side(), side()


def packets(pcm):
    """Mã hoá IMA4 (QuickTime): mỗi gói 64 mẫu = 34 byte mỗi kênh."""
    caf = subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-",
         "-c:a", "adpcm_ima_qt", "-f", "caf", "-"],
        input=pcm.tobytes(), stdout=subprocess.PIPE, check=True,
    ).stdout
    # ffmpeg ghi ra ống nên không điền được độ dài khối `data`; khối đó bắt đầu bằng 4 byte số lần sửa.
    start = caf.index(b"data") + 4 + 8 + 4
    return caf[start:start + pcm.shape[0] // PACKET_FRAMES * PACKET_BYTES]


def write(name, channels, loudness):
    stereo = np.stack(channels, axis=1)
    stereo -= stereo.mean(axis=0)
    stereo *= loudness / np.sqrt(np.mean(stereo ** 2))
    stereo = np.tanh(stereo * 1.05) / 1.05  # ghìm đỉnh của tiếng nổ lách tách
    pcm = (np.clip(stereo, -1, 1) * 32767).astype("<i2")
    # Bộ mã hoá cần vài chục mẫu mới bám kịp tín hiệu: cho nó chạy đà bằng đoạn cuối rồi bỏ các gói chạy đà, không thì
    # mỗi vòng lặp nghe một tiếng "tách".
    lead = PACKET_FRAMES * 50
    data = packets(np.concatenate([pcm[-lead:], pcm]))[50 * PACKET_BYTES:]
    assert len(data) == COUNT // PACKET_FRAMES * PACKET_BYTES
    description = struct.pack(">d4sIIIII", RATE, b"ima4", 0, PACKET_BYTES, PACKET_FRAMES, 2, 0)
    target = OUTPUT / f"{name}.caf"
    target.write_bytes(
        b"caff" + struct.pack(">HH", 1, 0)
        + b"desc" + struct.pack(">q", len(description)) + description
        + b"data" + struct.pack(">q", len(data) + 4) + struct.pack(">I", 0) + data
    )
    print(f"{target.name}: {target.stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    write("tts-music-rain", rain(np.random.default_rng(11)), 0.12)
    write("tts-music-waves", waves(np.random.default_rng(22)), 0.13)
    write("tts-music-fire", fire(np.random.default_rng(33)), 0.10)
    write("tts-music-wind", wind(np.random.default_rng(44)), 0.12)
