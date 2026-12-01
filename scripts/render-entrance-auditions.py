#!/usr/bin/env python3
"""Render the twelve original entrance voice auditions with Kokoro-ONNX 0.6.1."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
import onnxruntime
from kokoro_onnx import Kokoro
from scipy.io import wavfile
from scipy import signal

ROOT = Path(__file__).resolve().parents[1]


def render(synth, sentence, profile):
    weight = profile['primary_weight']
    primary = synth.get_voice_style(profile['primary'])
    secondary = synth.get_voice_style(profile['secondary'])
    style = primary * weight + secondary * (1-weight)
    samples, rate = synth.create(sentence, style, speed=profile['speed'], lang=profile['dialect'],
                                 sentence_pause=.13, clause_pause=.055)
    samples = signal.sosfilt(signal.butter(2,72,'highpass',fs=rate,output='sos'),samples)
    audible = np.flatnonzero(np.abs(samples) > .006)
    if audible.size:
        samples = samples[max(0,audible[0]-int(rate*.045)):audible[-1]+int(rate*.09)]
    samples = np.concatenate((samples,np.zeros(int(rate*.025))))
    samples *= .12 / max(.045,np.sqrt(np.mean(samples**2)))
    return rate, (np.tanh(samples * 1.08) * .89 * 32767).astype(np.int16)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--model',required=True,type=Path)
    parser.add_argument('--voices',required=True,type=Path)
    parser.add_argument('--output',required=True,type=Path)
    args = parser.parse_args()
    sheet = json.loads((ROOT/'art/character-intros/voice-auditions.json').read_text())
    for path, expected in ((args.model,sheet['model_sha256']),(args.voices,sheet['voices_sha256'])):
        with path.open('rb') as stream:
            if hashlib.file_digest(stream,'sha256').hexdigest() != expected:
                parser.error(f'{path} does not match the audition model release.')
    options = onnxruntime.SessionOptions()
    options.intra_op_num_threads = 2
    options.inter_op_num_threads = 1
    model = onnxruntime.InferenceSession(str(args.model), sess_options=options, providers=['CPUExecutionProvider'])
    synth = Kokoro.from_session(model,str(args.voices))
    dialogue = json.loads((ROOT/'godot/data/entrance_dialogue.json').read_text())
    args.output.mkdir(parents=True,exist_ok=True)
    for fighter, profile in sheet['fighters'].items():
        first, second, variant, side = profile['line_id'].split('-')
        sentence = dialogue[f'{first}-{second}']['ab'.index(variant)][int(side[1])-1]
        for read in 'AB':
            rate, samples = render(synth,sentence,profile[read])
            wavfile.write(args.output/f'{fighter}-{read}.wav',rate,samples)


if __name__ == '__main__':
    main()
