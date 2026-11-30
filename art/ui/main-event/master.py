"""Make the game's title films from three 60 Hz Godot camera captures."""

import argparse
import json
import subprocess
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / 'godot/assets/ui/main-event'
RATE = 48_000
FPS = 30
LEADER_FRAMES = 12
CLOSEUPS = [(0.64, 0.46), (0.56, 0.47), (0.62, 0.49)]
INTERMEDIATE = ['-c:v', 'libx264', '-threads', '2', '-preset', 'fast', '-crf', '13', '-pix_fmt', 'yuv420p']


def ffmpeg(*arguments):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', *map(str, arguments)], check=True)


def prepare_exchange(directory, card, index):
    source = directory / f'final-{index}.avi'
    frame_count = sum(shot['last'] - shot['first'] + 1 for shot in card['shots']) // 2
    image = directory / f'v-{index}.mp4'
    audio = directory / f's-{index}.wav'
    # The Movie Writer captures an initialization frame before the first simulation tick.
    grade = 'trim=start_frame=1,setpts=PTS-STARTPTS,fps=30,scale=1280:720:flags=lanczos,eq=contrast=1.035:saturation=1.09'
    ffmpeg('-threads', 2, '-i', source, '-vf', grade, '-frames:v', frame_count, '-an', *INTERMEDIATE, image)
    ffmpeg('-ss', 1 / 60, '-i', source, '-t', frame_count / FPS, '-vn', '-ac', 2, '-ar', RATE, '-c:a', 'pcm_f32le', audio)
    return image, audio, frame_count


def band_limited_noise(samples, low, high, rng):
    poles = butter(3, [low, high], fs=RATE, btype='bandpass', output='sos')
    signal = sosfilt(poles, rng.normal(size=samples))
    return signal / max(0.005, np.std(signal))


def add_voice(track, start_seconds, voice, pan=0):
    start = round(start_seconds * RATE)
    count = min(len(voice), len(track) - start)
    if count <= 0:
        return
    if voice.ndim == 1:
        voice = voice[:, None] * np.sqrt([[(1 - pan) / 2, (1 + pan) / 2]])
    track[start:start + count] += voice[:count]


def sound_mix(directory, end, order, exchanges, duration):
    count = round(duration * RATE)
    time = np.arange(count) / RATE
    rng = np.random.default_rng(671 + end)
    track = np.zeros((count, 2))
    room_fade = np.minimum(1, time / .22) * np.clip((duration - time) / .18, 0, 1)
    for channel in range(2):
        room = .42 + .22 * np.sin(time * 2.1 + channel * .4) + .23 * np.sin(time * .7 + 1.6)
        crowd = .014 * band_limited_noise(count, 135, 1000, rng) + .003 * band_limited_noise(count, 1200, 4500, rng)
        track[:, channel] += crowd * room * room_fade

    bell_time = np.arange(round(RATE * .70)) / RATE
    partials = [(386, .23, .21), (773, .09, .13), (1115, .077, .20), (1987, .046, .13), (2917, .032, .11)]
    bell = sum(gain * np.sin(2 * np.pi * frequency * bell_time) * np.exp(-bell_time / decay)
               for frequency, gain, decay in partials)
    add_voice(track, .085, bell * -np.expm1(-bell_time / .0018), -.2)

    cursor = LEADER_FRAMES / FPS
    for shot, index in enumerate(order):
        _, audio_path, frames = exchanges[index]
        sample_rate, recorded = wavfile.read(audio_path)
        if sample_rate != RATE:
            raise ValueError(f'Expected {RATE} Hz combat effects in {audio_path}')
        envelope = np.minimum(1, np.arange(len(recorded)) / 290) * np.minimum(1, np.arange(len(recorded))[::-1] / 900)
        add_voice(track, cursor, recorded * envelope[:, None] * .96)
        if shot:
            tick = np.arange(round(RATE * .09)) / RATE
            brush = .029 * band_limited_noise(len(tick), 800, 4400, rng) * np.sin(np.pi * tick / .09) ** 2
            add_voice(track, cursor - .023, brush, -.22 if shot == 1 else .25)
        cursor += frames / FPS

    tail = np.arange(round(RATE * .24)) / RATE
    lock = (.17 * np.sin(2 * np.pi * 87 * tail) * np.exp(-tail / .11)
            + .08 * np.sin(2 * np.pi * 302 * tail) * np.exp(-tail / .046)) * -np.expm1(-tail / .001)
    add_voice(track, duration - .19, lock, .12)
    track *= np.minimum(1, np.maximum(0, duration - time) / .035)[:, None]
    track = np.tanh(track * 1.16)
    track *= min(1.5, .79 / max(.001, np.max(np.abs(track))))
    mix = directory / f'mix-{end}.wav'
    wavfile.write(mix, RATE, np.int16(track * 32767))
    return mix


def assemble(directory, cards, exchanges, end):
    order = [(end + 1) % 3, (end + 2) % 3, end]
    first = order[0]
    x, y = CLOSEUPS[first]
    leader = directory / f'leader-{end}.mp4'
    crop = (f"scale=1920:-1,zoompan=z='1.47+0.085*(on/11)':x='iw*{x}-iw/zoom*0.53':"
            f"y='ih*{y}-ih/zoom*0.53':d=12:s=1280x720:fps=30,eq=brightness=-0.035:contrast=1.045,fade=t=in:st=0:d=0.10")
    ffmpeg('-i', ART / (cards[first]['card'] + '.webp'), '-vf', crop, '-frames:v', LEADER_FRAMES, '-an', *INTERMEDIATE, leader)
    clips = [leader] + [exchanges[i][0] for i in order]
    cut = directory / f'cut-{end}.txt'
    cut.write_text(''.join(f"file '{clip.name}'\n" for clip in clips))
    duration = (LEADER_FRAMES + sum(exchanges[i][2] for i in order)) / FPS
    mix = sound_mix(directory, end, order, exchanges, duration)
    film = ART / (cards[end]['card'] + '.ogv')
    ffmpeg('-f', 'concat', '-safe', 1, '-i', cut, '-i', mix, '-map', '0:v:0', '-map', '1:a:0', '-vf', 'setsar=1',
           '-t', duration, '-c:v', 'libtheora', '-q:v', 8, '-g', 30, '-pix_fmt', 'yuv420p', '-c:a', 'libvorbis', '-q:a', 5, film)
    print(f'{film.name}   {duration:.2f}s')


def navigation_sounds():
    for name, frequency, length in [('move', 620, .105), ('confirm', 260, .22)]:
        rng = np.random.default_rng(982)
        t = np.arange(round(RATE * length)) / RATE
        click = (.15 * band_limited_noise(len(t), 460, 3600, rng) * np.exp(-t / .014)
                 + .10 * np.sin(2 * np.pi * frequency * t) * np.exp(-t / .037)) * -np.expm1(-t / .001)
        if name == 'confirm':
            click += .07 * np.sin(2 * np.pi * 104 * t) * np.exp(-t / .07) * -np.expm1(-t / .004)
        wavfile.write(ART / (name + '.wav'), RATE, np.int16(click * 32767))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('capture_directory', type=Path, help='Folder containing final-0.avi through final-2.avi')
    args = parser.parse_args()
    directory = args.capture_directory.resolve()
    recipes = json.loads(Path(__file__).with_name('exchanges.json').read_text())
    rushes = [prepare_exchange(directory, recipe, i) for i, recipe in enumerate(recipes)]
    for i in range(len(recipes)):
        assemble(directory, recipes, rushes, i)
    navigation_sounds()
