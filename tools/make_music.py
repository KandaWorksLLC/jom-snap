"""Builds JomSnap/Resources/Music/*.m4a: one seamless loop per screen, from CC0 tracks on OpenGameArt.

Usage: python3 tools/make_music.py <dir of source WAVs> <output dir>

The source dir holds each track decoded to 44.1 kHz stereo float WAV, named as in SOURCES, e.g.
    ffmpeg -nostdin -i "hella bumps_0.mp3" -ac 2 -ar 44100 -c:a pcm_f32le title.wav

Each output file is [last 8192 frames of the loop][the loop][first 8192 frames of the loop], normalized to about
-16 LUFS (peaks at or under -1 dBFS) and encoded as AAC. The app (Music.swift) plays [8192, 8192 + N) over and
over: any N-frame window of that file is one whole loop, so the seam is click-free however many AAC priming
frames the decoder strips. N for each track goes into Music.Track.frames.

How each loop is closed (tempo and first beat measured from onsets; all four tempos are whole numbers):
- tail: cut a whole number of bars from the first beat; whatever rings past the cut is folded back onto the start.
- xfade: the composer's own whole-file loop; a 192-frame crossfade at the seam removes its small click.
- song: the whole song with a short fade in and out, for the long results tune.
- oneshot: the fanfare, padded with silence instead of loop context.
"""
import os, struct, subprocess, sys, tempfile
import numpy as np

SR = 44100
PRE = 8192

def bar(bpm, bars): return int(round(bars * 4 * 60 / bpm * SR))

# name: (source WAV, first frame, loop frames, how to close the loop, AAC bitrate)
SOURCES = {
    'MusicTitle':   ('title',   6014, bar(123, 30), 'tail', '160k'),        # Hella Bumps, 123 BPM, 30 bars
    'MusicLobby':   ('lobby',   0,    2822400,      'xfade', '160k'),       # Children's March Theme, 64 s loop
    'MusicFactory': ('factory', 0,    bar(96, 47),  'tail:6615', '160k'),   # Rhythm Factory, 96 BPM, 47 bars
    'MusicHouse':   ('house',   1445, bar(128, 36), 'tail', '160k'),        # Funky House, 128 BPM, 36 bars
    'MusicAwake':   ('awake',   0,    2527522,      'xfade', '160k'),       # Awake! (Megawall-10), 32 bars at 134 BPM
    'MusicBoss':    ('boss',    0,    5443200,      'xfade', '160k'),       # Epic Boss Battle, 90 bars at 175 BPM
    'MusicResults': ('results', 0,    int(round(223.4 * SR)), 'song', '128k'),  # Post-Adventure Tea Party
    'MusicFanfare': ('fanfare', 3660, 169785 - 3660, 'oneshot', '160k'),    # Victory
}

def read_f32(path):
    data = open(path, 'rb').read()
    pos, fmt, pcm = 12, None, None
    while pos < len(data):
        cid, size = data[pos:pos + 4], struct.unpack('<I', data[pos + 4:pos + 8])[0]
        body = data[pos + 8:pos + 8 + size]
        if cid == b'fmt ': fmt = struct.unpack('<HHIIHH', body[:16])
        elif cid == b'data': pcm = np.frombuffer(body, dtype='<f4')
        pos += 8 + size + (size & 1)
    return pcm.reshape(-1, fmt[1]).astype(np.float64), fmt[2]

def write_f32(path, x):
    data = x.astype('<f4').tobytes()
    ch = x.shape[1]
    hdr = b'RIFF' + struct.pack('<I', 36 + len(data)) + b'WAVE'
    hdr += b'fmt ' + struct.pack('<IHHIIHH', 16, 3, ch, SR, SR * ch * 4, ch * 4, 32)
    hdr += b'data' + struct.pack('<I', len(data))
    open(path, 'wb').write(hdr + data)

def loudness(path):
    r = subprocess.run(['ffmpeg', '-nostdin', '-hide_banner', '-i', path, '-af', 'ebur128=peak=true', '-f', 'null', '-'],
                       capture_output=True, text=True, stdin=subprocess.DEVNULL)
    tail = r.stderr[r.stderr.rfind('Summary:'):]
    return float(tail.split('I:')[1].split('LUFS')[0]), float(tail.split('Peak:')[1].split('dBFS')[0])

def main(src_dir, out_dir):
    tmp = tempfile.mkdtemp()   # Working WAVs stay out of the app's resources.
    for name, (src, s, n, mode, rate) in SOURCES.items():
        x, sr = read_f32(f'{src_dir}/{src}.wav')
        assert sr == SR
        if mode.startswith('tail'):
            L = x[s:s + n].copy()
            t = x[s + n:]
            if ':' in mode: t = t[:int(mode.split(':')[1])]
            L[:len(t)] += t * (0.5 * (1 + np.cos(np.linspace(0, np.pi, len(t)))))[:, None]
        elif mode == 'xfade':
            k = 192
            L = x[s:s + n - k].copy()
            ramp = np.linspace(0, 1, k)[:, None]
            L[:k] = x[s:s + k] * ramp + x[s + n - k:s + n] * (1 - ramp)
        elif mode == 'song':
            L = x[s:s + n].copy()
            k = int(0.005 * SR); L[:k] *= np.linspace(0, 1, k)[:, None]
            k = int(0.3 * SR); L[-k:] *= np.linspace(1, 0, k)[:, None]
        else:
            L = x[s:s + n].copy()
            k = int(0.015 * SR); L[-k:] *= np.linspace(1, 0, k)[:, None]
        N = len(L)
        write_f32(f'{tmp}/{name}.loop.wav', L)
        lufs, peak = loudness(f'{tmp}/{name}.loop.wav')
        gain = 10 ** (min(-16.0 - lufs, -1.0 - peak) / 20)
        z = np.zeros((PRE, 2))
        body = np.vstack([z, L, z]) if mode == 'oneshot' else np.vstack([L[N - PRE:], L, L[:PRE]])
        write_f32(f'{tmp}/{name}.ctx.wav', body * gain)
        subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-y', '-i', f'{tmp}/{name}.ctx.wav', '-c:a', 'aac',
                        '-b:a', rate, '-map_metadata', '-1', f'{out_dir}/{name}.m4a'], check=True, stdin=subprocess.DEVNULL)
        print(f'{name}: frames {N} ({N / SR:.3f} s), {lufs:.1f} LUFS in')

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
