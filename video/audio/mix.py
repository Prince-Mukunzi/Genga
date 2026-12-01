"""Mixes the song with sound effects tuned to its key (A minor, 120 BPM).

Needs audio/lets-move.mp3: "Let's Move" by Michael Ramir C., from Mixkit.
"""

import subprocess, wave
import numpy as np

SR = 44100
LENGTH = 43.0
# Puts the song's first drop (16.01 s) on the logo and its second (32.01 s) on the fee total.
SONG_START = 13.51

rng = np.random.default_rng(7)
size = int(SR * LENGTH)

raw = subprocess.run(
    ['ffmpeg', '-v', 'error', '-ss', str(SONG_START), '-t', str(LENGTH), '-i', 'audio/lets-move.mp3', '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'],
    capture_output=True, check=True,
).stdout
music = np.frombuffer(raw, np.float32).reshape(-1, 2)[:size].astype(float)

dry = np.zeros((size, 2))
echo = np.zeros((size, 2))
duck = np.ones(size)

A5, C6, D6, E6, G6, A6, C7, E7 = 880.0, 1046.5, 1174.7, 1318.5, 1568.0, 1760.0, 2093.0, 2637.0
SCALE = [440.0, 523.25, 587.33, 659.25, 783.99, A5, C6, D6, E6, G6, A6]


def t_of(seconds):
    return np.arange(int(seconds * SR)) / SR


def place(at, sound, gain, pan=0.0, send=0.0):
    start = int(at * SR)
    if start >= size:
        return
    part = sound[: size - start] * gain
    stereo = np.stack([part * min(1, 1 - pan), part * min(1, 1 + pan)], 1)
    dry[start : start + len(part)] += stereo
    echo[start : start + len(part)] += stereo * send


def dip(at, depth=0.3, hold=0.28):
    start = int(at * SR)
    n = min(int(hold * SR), size - start)
    if n > 0:
        duck[start : start + n] = np.minimum(duck[start : start + n], 1 - depth * (1 - np.linspace(0, 1, n) ** 2))


def pluck(pitch, decay=0.12):
    t = t_of(decay * 5)
    body = np.sin(2 * np.pi * pitch * t) + 0.35 * np.sin(4 * np.pi * pitch * t) * np.exp(-t / (decay * 0.4))
    return body * np.exp(-t / decay) * np.minimum(1, t / 0.003)


def click():
    t = t_of(0.025)
    noise = np.diff(rng.uniform(-1, 1, len(t) + 1))
    return (0.6 * noise + 0.5 * np.sin(2 * np.pi * A6 * t)) * np.exp(-t / 0.004)


def swoosh(length):
    n = int(length * SR)
    x = np.linspace(0, 1, n)
    spectrum = np.fft.rfft(rng.uniform(-1, 1, n))
    freq = np.fft.rfftfreq(n, 1 / SR)
    low = np.fft.irfft(spectrum * np.exp(-(((freq - 700) / 600) ** 2)), n)
    high = np.fft.irfft(spectrum * np.exp(-(((freq - 3800) / 2200) ** 2)), n)
    out = (low * (1 - x) + high * x) * x**2.2 * np.minimum(1, (1 - x) / 0.08)
    return out / np.abs(out).max()


def impact():
    t = t_of(0.9)
    # Falls onto A1 so the thump sits under the bass line.
    phase = 2 * np.pi * (55 * t + 60 * 0.05 * (1 - np.exp(-t / 0.05)))
    thump = np.sin(phase) * np.exp(-t / 0.22)
    air = rng.uniform(-1, 1, len(t)) * np.exp(-t / 0.05) * 0.18
    return thump + air


def hit(at, gain=0.5):
    place(at, impact(), gain)
    dip(at)


def whoosh_into(at, length=0.5, gain=0.2, pan=0.0):
    place(at - length, swoosh(length), gain, pan)


def chime(at, notes=(A5, C6, E6), gain=0.16):
    for i, pitch in enumerate(notes):
        place(at + i * 0.0625, pluck(pitch, 0.28), gain, (i - 1) * 0.35, send=0.6)
    dip(at, 0.22, 0.45)


def tap(at, gain=0.3):
    place(at, click(), gain)


def message(at, gain=0.14, pan=0.0):
    place(at, pluck(E6, 0.07), gain, pan, send=0.25)
    place(at + 0.06, pluck(A6, 0.1), gain, pan, send=0.25)


def s(scene, frame):
    return scene + frame / 60


HOOK, WALLET, BANKS, CAPTURE, FEES, SYNC = 0, 3, 9.5, 13.5, 17, 20
KEYS, PAD, RECUR, REPORTS, CLOSE = 24, 27, 33.5, 36.5, 39.5

for i, frame in enumerate([5, 22, 30, 45, 52.5, 60, 67.5, 75, 82.5, 87]):
    message(s(HOOK, frame), 0.17 - i * 0.006, (-1) ** i * 0.4)
whoosh_into(s(HOOK, 150), 0.7, 0.3)
hit(s(HOOK, 150), 0.6)
chime(s(HOOK, 150), (A5, E6, A6), 0.12)

for scene in (WALLET, BANKS, CAPTURE, FEES, SYNC, KEYS, PAD, RECUR, REPORTS, CLOSE):
    whoosh_into(scene, 0.4, 0.14, (-1) ** int(scene) * 0.3)

tap(s(WALLET, 60))
whoosh_into(s(WALLET, 150), 0.7, 0.22)
hit(s(WALLET, 150))
for i, pitch in enumerate([A5, C6, E6]):
    place(s(WALLET, 150 + i * 5), pluck(pitch, 0.1), 0.13, (i - 1) * 0.5, send=0.4)
for i in range(12):
    place(s(WALLET, 210 + i * 3.75), pluck(SCALE[i % 11] * 2, 0.025), 0.07)
whoosh_into(s(WALLET, 300), 0.4, 0.22)
hit(s(WALLET, 300))

for i in range(8):
    place(s(BANKS, 8 + i * 15), pluck(SCALE[i + 3], 0.11), 0.17, (-1) ** i * 0.35, send=0.45)
    tap(s(BANKS, 8 + i * 15), 0.1)
whoosh_into(s(BANKS, 150), 0.5, 0.2)
chime(s(BANKS, 150), (A5, C6, E6, A6), 0.12)

message(s(CAPTURE, 15), 0.22)
whoosh_into(s(CAPTURE, 90), 0.28, 0.24)
hit(s(CAPTURE, 90), 0.4)
tap(s(CAPTURE, 150))
place(s(CAPTURE, 154), pluck(E6, 0.14), 0.15, send=0.4)

tap(s(FEES, 30))
whoosh_into(s(FEES, 60), 0.25, 0.14)
place(s(FEES, 60), pluck(E6, 0.18), 0.18, send=0.5)
whoosh_into(s(FEES, 90), 0.5, 0.26)
hit(s(FEES, 90), 0.55)
chime(s(FEES, 90))
for i in range(6):
    place(s(FEES, 90 + i * 3.75), pluck(SCALE[5 + i], 0.03), 0.09)

whoosh_into(s(SYNC, 56), 0.3, 0.14)
message(s(SYNC, 54), 0.13)
place(s(SYNC, 75), pluck(A5, 0.1), 0.14, send=0.3)
tap(s(SYNC, 105), 0.4)
whoosh_into(s(SYNC, 120), 0.25, 0.28)
hit(s(SYNC, 120), 0.45)
chime(s(SYNC, 120), (A5, C6, E6, A6, C7), 0.14)
whoosh_into(s(SYNC, 186), 0.35, 0.18)
tap(s(SYNC, 198), 0.2)

for i in range(9):
    tap(s(KEYS, 15 + i * 15), 0.24)
    place(s(KEYS, 15 + i * 15), pluck(SCALE[i], 0.06), 0.14, send=0.2)
hit(s(KEYS, 150), 0.45)
chime(s(KEYS, 150))

tap(s(PAD, 30))
for i in range(4):
    place(s(PAD, 60 + i * 7.5), pluck(SCALE[5 + i], 0.08), 0.15, (-1) ** i * 0.4, send=0.35)
whoosh_into(s(PAD, 135), 0.3, 0.18)
tap(s(PAD, 150), 0.25)
tap(s(PAD, 180))
whoosh_into(s(PAD, 195), 0.25, 0.14)
for i in range(4):
    tap(s(PAD, 210 + i * 15), 0.22)
tap(s(PAD, 270), 0.4)
hit(s(PAD, 285), 0.4)
for i in range(20):
    place(s(PAD, 291 + i * 2), pluck(SCALE[i % 5 + 5] * 2, 0.012), 0.07, (i % 2) - 0.5)
chime(s(PAD, 345), (E6, A6), 0.14)

whoosh_into(s(RECUR, 60), 0.4, 0.18)
for i in range(5):
    place(s(RECUR, 60 + i * 7.5), pluck(SCALE[10 - i], 0.09), 0.15, (-1) ** i * 0.45, send=0.35)

for i in range(12):
    place(s(REPORTS, 14 + i * 3.75), pluck(SCALE[i % 11], 0.05), 0.11, i / 6 - 1)
whoosh_into(s(REPORTS, 75), 0.35, 0.2)
hit(s(REPORTS, 75), 0.4)

whoosh_into(s(CLOSE, 60), 0.9, 0.34)
hit(s(CLOSE, 60), 0.7)
chime(s(CLOSE, 60), (A5, C6, E6, A6, E7), 0.15)
chime(s(CLOSE, 105), (E6, A6), 0.09)

# Dotted-eighth echo, in time with the song.
delay = int(0.375 * SR)
tail = echo.copy()
for repeat in range(1, 5):
    shift = repeat * delay
    dry[shift:] += tail[:-shift, ::-1 if repeat % 2 else 1] * 0.42**repeat

level = np.ones(size)
fade_in, fade_out = int(0.25 * SR), int(2.0 * SR)
level[:fade_in] = np.linspace(0, 1, fade_in)
level[-fade_out:] = np.linspace(1, 0, fade_out) ** 1.4

mix = music * (level * duck)[:, None] * 0.9 + dry * 0.95
mix[-int(0.15 * SR):] *= np.linspace(1, 0, int(0.15 * SR))[:, None]
mix = np.tanh(mix * 1.05) / 1.05

with wave.open('capture/mix-raw.wav', 'wb') as out:
    out.setnchannels(2)
    out.setsampwidth(2)
    out.setframerate(SR)
    out.writeframes((np.clip(mix, -1, 1) * 32767).astype('<i2').tobytes())

subprocess.run(
    ['ffmpeg', '-v', 'error', '-y', '-i', 'capture/mix-raw.wav', '-af', 'loudnorm=I=-14:TP=-1.2:LRA=14', '-ar', str(SR), 'public/mix.wav'],
    check=True,
)
print('sfx peak', round(float(np.abs(dry).max()), 3), 'music rms', round(float(np.sqrt((music**2).mean())), 3))
