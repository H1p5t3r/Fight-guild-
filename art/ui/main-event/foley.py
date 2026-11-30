"""Rebuild the match-day coin toss effects with NumPy and SciPy."""

from pathlib import Path

import numpy as np
from scipy.io.wavfile import write
from scipy.signal import butter, sosfilt

ASSETS = Path(__file__).resolve().parents[3] / 'godot/assets/ui/main-event'
RATE = 48_000
FLICK = .84
CUT = 2.05
CONTACT = 2.45
DURATION = 4.37
RNG = np.random.default_rng(1379)


def noise(length, low, high, rng=RNG):
    filt = butter(3, [low, high], fs=RATE, btype='bandpass', output='sos')
    sample = sosfilt(filt, rng.normal(size=length))
    return sample / max(.001, np.std(sample))


def voice(track, at, mono, pan):
    start = round(at * RATE)
    count = min(len(mono), len(track) - start)
    track[start:start + count] += mono[:count, None] * np.sqrt([[(1-pan)/2, (1+pan)/2]])


def rustle(track, at, duration, strength, pan, frequencies):
    x = np.arange(round(duration * RATE)) / (duration * RATE)
    cloth = noise(len(x), *frequencies) * np.sin(np.pi * x) ** 2
    voice(track, at, strength * cloth * (.70 + .30*np.cos(2*np.pi*2.7*x)), pan)


def coin(track, at, strength, pan):
    t = np.arange(round(.54 * RATE)) / RATE
    partials = [(2460, .34, .077), (3925, .23, .066), (5680, .22, .058), (7162, .12, .046)]
    ring = sum(gain * np.sin(2*np.pi*freq*t) * np.exp(-t/decay) for freq, gain, decay in partials)
    strike = noise(len(t), 950, 6300) * np.exp(-t/.005)
    voice(track, at, strength * (.68*ring+.14*strike) * -np.expm1(-t/.0009), pan)


def opening():
    t = np.arange(round(DURATION * RATE)) / RATE
    mix = np.zeros((len(t), 2))
    fade = np.clip(t/.16, 0, 1) * np.clip((DURATION-t)/.46, 0, 1)
    stands = 1 - .66 * np.clip((t-CUT)/.20, 0, 1)
    for channel in range(2):
        wind = noise(len(t), 76, 470) * .010
        crowd = noise(len(t), 320, 1450) * (.009 + .003*np.cos(t*3+channel*.64))
        mix[:, channel] = (wind+crowd)*fade*stands
    rustle(mix,.17,.36,.043,-.40,(340,2250))
    rustle(mix,.65,.15,.048,-.34,(430,3200))
    coin(mix,FLICK,.94,-.27)
    rustle(mix,FLICK-.026,.13,.065,-.26,(590,3390))
    rustle(mix,1.11,.83,.018,.04,(460,2700))
    wood = np.arange(round(.21*RATE)) / RATE
    knock = (.49*np.sin(2*np.pi*137*wood)*np.exp(-wood/.036)
             + .22*noise(len(wood),160,880)*np.exp(-wood/.018)) * -np.expm1(-wood/.0014)
    voice(mix,CONTACT,knock*.84,.32)
    for later, gain in [(0,1),(.117,.40),(.205,.17)]:
        coin(mix,CONTACT+later,gain,.27+later*.18)
    rustle(mix,CONTACT+.065,.30,.030,.36,(770,3800))
    mix *= .84 / max(.001, np.abs(mix).max())
    write(ASSETS/'coin-toss'/'opening.wav',RATE,np.int16(mix*32767))


def navigation():
    for name, frequency, length in [('move',620,.105),('confirm',260,.22)]:
        t = np.arange(round(RATE * length)) / RATE
        click = (.15*noise(len(t),460,3600,np.random.default_rng(982))*np.exp(-t/.014)
                 + .10*np.sin(2*np.pi*frequency*t)*np.exp(-t/.037)) * -np.expm1(-t/.001)
        if name == 'confirm':
            click += .07*np.sin(2*np.pi*104*t)*np.exp(-t/.07)*-np.expm1(-t/.004)
        write(ASSETS/(name+'.wav'),RATE,np.int16(click*32767))


if __name__ == '__main__':
    opening()
    navigation()
