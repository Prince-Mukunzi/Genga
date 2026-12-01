import math, random, struct, sys, wave

RATE = 44100
LENGTH = 43.0
mix = [0.0] * int(RATE * LENGTH)
rng = random.Random(7)


def add(at, seconds, voice, gain):
    start = int(at * RATE)
    for i in range(int(seconds * RATE)):
        if start + i < len(mix):
            mix[start + i] += gain * voice(i / RATE, seconds)


def kick(t, _):
    phase = 2 * math.pi * (45 * t + 110 * 0.045 * (1 - math.exp(-t / 0.045)))
    return math.sin(phase) * math.exp(-t / 0.13)


def drop(t, _):
    return math.sin(2 * math.pi * (38 * t + 30 * 0.2 * (1 - math.exp(-t / 0.2)))) * math.exp(-t / 0.45)


def hat(t, _):
    return (rng.random() - rng.random()) * math.exp(-t / 0.018)


def clap(t, _):
    return (rng.random() - rng.random()) * (math.exp(-t / 0.07) if t > 0.012 else 0.6)


def tick(t, _):
    return math.sin(2 * math.pi * 2100 * t) * math.exp(-t / 0.006)


def ding(t, _):
    return (math.sin(2 * math.pi * 1318.5 * t) + 0.5 * math.sin(2 * math.pi * 1976 * t)) * math.exp(-t / 0.18)


def note(pitch, decay):
    def voice(t, length):
        attack = min(1.0, t / 0.008) * min(1.0, (length - t) / 0.02)
        body = math.sin(2 * math.pi * pitch * t) + 0.25 * math.sin(4 * math.pi * pitch * t)
        return body * math.exp(-t / decay) * attack

    return voice


def whoosh(rise):
    state = [0.0]

    def voice(t, length):
        x = t / length
        shape = x**rise * (1 - x) ** 0.35
        state[0] += (0.03 + 0.4 * x) * (rng.random() * 2 - 1 - state[0])
        return state[0] * shape * 3

    return voice


def frames(scene, frame):
    return scene + frame / 60


HOOK, WALLET, BANKS, CAPTURE, FEES, SYNC = 0, 3, 9.5, 13.5, 17, 20
KEYS, PAD, RECUR, REPORTS, CLOSE = 24, 27, 33.5, 36.5, 39.5

# Groove: four to the floor from the first drop, with an A minor bass walk.
roots = [55.0, 43.65, 65.41, 49.0]
beats = int(CLOSE * 2) - int(WALLET * 2)
for step in range(beats):
    at = WALLET + step * 0.5
    root = roots[(step // 4) % len(roots)]
    add(at, 0.4, kick, 0.5)
    add(at + 0.25, 0.08, hat, 0.12)
    add(at + 0.25, 0.22, note(root * 2, 0.12), 0.2)
    if step % 2:
        add(at, 0.18, clap, 0.16)
    if step % 4 == 0:
        add(at, 1.9, note(root * 4, 1.1), 0.07)
        add(at, 1.9, note(root * 6, 1.1), 0.05)

for i in range(16):
    add(frames(HOOK, round(92 * (i / 16) ** 0.62) - 4) + 0.05, 0.05, tick, 0.4)
for at in (0.0, 0.5, 1.0):
    add(at, 0.4, kick, 0.35)
add(1.0, 1.1, whoosh(2.0), 0.4)
add(frames(HOOK, 124), 0.43, whoosh(3.0), 0.7)
add(frames(HOOK, 150), 0.9, drop, 0.9)

for start in (WALLET, BANKS, CAPTURE, FEES, SYNC, KEYS, PAD, RECUR, REPORTS, CLOSE):
    add(start - 0.28, 0.45, whoosh(2.0), 0.42)

add(WALLET + 1.0, 0.05, tick, 0.5)
add(WALLET + 1.6, 0.9, whoosh(3.0), 0.55)
add(WALLET + 2.5, 1.4, drop, 0.75)
for i in range(18):
    add(WALLET + 3.5 + 0.9 * (i / 18) ** 1.6, 0.04, tick, 0.22)
add(WALLET + 4.62, 0.4, whoosh(2.5), 0.45)
add(WALLET + 5.0, 1.2, drop, 0.7)

for i in range(9):
    add(frames(BANKS, 6 + i * 13), 0.14, note(392 * 2 ** (i / 12), 0.06), 0.22)
add(frames(BANKS, 116), 1.0, drop, 0.65)

add(frames(CAPTURE, 14), 0.5, ding, 0.3)
add(frames(CAPTURE, 74), 0.28, whoosh(2.5), 0.5)
add(frames(CAPTURE, 90), 1.0, drop, 0.65)
add(frames(CAPTURE, 156), 0.05, tick, 0.6)

add(frames(FEES, 40), 0.05, tick, 0.6)
add(frames(FEES, 80), 0.5, ding, 0.22)
add(frames(FEES, 116), 1.0, drop, 0.7)

add(frames(SYNC, 46), 1.0, drop, 0.55)
add(frames(SYNC, 112), 0.05, tick, 0.6)
add(frames(SYNC, 108), 0.45, whoosh(3.0), 0.5)
add(frames(SYNC, 136), 0.7, ding, 0.35)
add(frames(SYNC, 136), 1.0, drop, 0.65)

for i in range(9):
    add(frames(KEYS, 18 + i * 12), 0.05, tick, 0.55)
    add(frames(KEYS, 18 + i * 12), 0.14, note(440 * 2 ** (i / 12), 0.05), 0.18)
add(frames(KEYS, 132), 1.0, drop, 0.75)

for i in range(12):
    add(frames(REPORTS, 14 + i * 3), 0.1, note(330 * 2 ** (i / 12), 0.04), 0.2)
add(frames(REPORTS, 76), 1.0, drop, 0.75)

add(frames(PAD, 30), 0.05, tick, 0.5)
add(frames(PAD, 52), 1.0, drop, 0.65)
for i in range(4):
    add(frames(PAD, 52 + i * 7), 0.12, note(523 * 2 ** (i / 6), 0.05), 0.2)
for frame in (150, 182, 192, 214, 222, 230, 238, 258):
    add(frames(PAD, frame), 0.05, tick, 0.5)
add(frames(PAD, 268), 1.0, drop, 0.7)
for i in range(20):
    add(frames(PAD, 274 + i * 2), 0.04, tick, 0.2)
add(frames(PAD, 322), 0.5, ding, 0.22)

add(frames(RECUR, 54), 1.0, drop, 0.65)
for i in range(5):
    add(frames(RECUR, 54 + i * 8), 0.14, note(440 * 2 ** (i / 6), 0.06), 0.2)

add(frames(CLOSE, 0), 1.0, whoosh(3.0), 0.75)
add(frames(CLOSE, 60), 2.0, drop, 0.95)
for pitch in (220.0, 261.63, 329.63, 440.0):
    add(frames(CLOSE, 60), 2.0, note(pitch, 0.9), 0.12)
add(frames(CLOSE, 100), 0.6, ding, 0.16)

peak = max(abs(v) for v in mix)
fade = int(0.5 * RATE)
data = bytearray()
for i, v in enumerate(mix):
    level = min(1.0, (len(mix) - i) / fade)
    data += struct.pack("<h", int(math.tanh(v / peak * 2.2) / math.tanh(2.2) * 0.89 * level * 32767))
with wave.open(sys.argv[1], "wb") as out:
    out.setnchannels(1)
    out.setsampwidth(2)
    out.setframerate(RATE)
    out.writeframes(bytes(data))
