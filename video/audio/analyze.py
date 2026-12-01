import subprocess, numpy as np

SR, HOP, N = 44100, 441, 2048
raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', 'audio/lets-move.mp3', '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
x = np.frombuffer(raw, np.float32)
frames = np.lib.stride_tricks.sliding_window_view(x, N)[::HOP] * np.hanning(N)
mag = np.abs(np.fft.rfft(frames, axis=1))
freq = np.fft.rfftfreq(N, 1 / SR)
flux = np.maximum(np.diff(np.log1p(10 * mag), axis=0), 0)
onset = flux.sum(1)
low = flux[:, freq < 150].sum(1)
fps = SR / HOP

def score(bpm, env):
    period = 60 * fps / bpm
    best = (0, 0)
    for phase in np.arange(0, period, 0.5):
        idx = np.round(np.arange(phase, len(env) - 1, period)).astype(int)
        value = env[idx].mean()
        if value > best[0]:
            best = (value, phase)
    return best

env = onset - np.convolve(onset, np.ones(50) / 50, 'same')
env = np.maximum(env, 0)
ranked = sorted(((score(b, env)[0], b) for b in np.arange(85, 175.01, 0.05)), reverse=True)
print('tempo candidates', [(round(float(b), 2), round(float(s), 2)) for s, b in ranked[:8]])
bpm = float(ranked[0][1])
period = 60 * fps / bpm
lowenv = np.maximum(low - np.convolve(low, np.ones(50) / 50, 'same'), 0)
phase = score(bpm, lowenv)[1]
first = (phase * HOP + N / 2) / SR
print('bpm', round(bpm, 3), 'kick phase s', round(first, 3), 'beat s', round(60 / bpm, 4))
print('bar  start  rms  lowband')
beat = 60 / bpm
bar = 4 * beat
t = first % beat
i = 0
while t + bar < len(x) / SR:
    seg = x[int(t * SR):int((t + bar) * SR)]
    spec = np.abs(np.fft.rfft(seg))
    f = np.fft.rfftfreq(len(seg), 1 / SR)
    print(i, round(t, 2), round(float(np.sqrt((seg ** 2).mean())), 3), round(float(spec[f < 150].sum() / 1000), 2))
    t += bar
    i += 1
