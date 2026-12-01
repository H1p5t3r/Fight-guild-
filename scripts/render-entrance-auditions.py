#!/usr/bin/env python3
"""Render the twelve original entrance voice auditions with Kokoro-ONNX 0.6.1."""
import argparse
import hashlib
import json
import subprocess
import zipfile
from pathlib import Path

import numpy as np
import onnxruntime
from kokoro_onnx import Kokoro
from scipy.io import wavfile
from scipy import signal

from entrance_lines import ROOT, dialogue_rows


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


def game_recordings(synth, sheet, output):
    """One independently decodable Ogg per cue. The zip also works inside a PCK."""
    ceremony = json.loads((ROOT/'godot/data/match_ceremony.json').read_text())
    narrator = {"primary":"af_heart", "secondary":"af_alloy", "primary_weight":.64,
                "speed":.94, "dialect":"en-us"}
    jobs = [(identifier, line, sheet['fighters'][actor]['A'], False)
            for identifier, actor, _, _, line, _, _ in dialogue_rows()]
    calls = list(ceremony['opening']) + ['First scrum!', 'Second scrum!', 'Final down!',ceremony['releaseCall']]
    for identifier, line in zip(('stands','guilds','round-1','round-2','round-3','release'), calls):
        jobs.append(('announcer-'+identifier,line,narrator,True))
    output.mkdir(parents=True,exist_ok=True)
    cues = {}
    with zipfile.ZipFile(output/'guide-cast.zip','w',compression=zipfile.ZIP_STORED) as pack:
        for identifier, line, profile, is_call in jobs:
            rate, pcm = render(synth,line,profile)
            dry = pcm.astype(float)/32768
            if is_call:
                # A few short physical reflections put the announcer over the field.
                # Fighters remain close and dry enough to understand at normal volume.
                samples = np.pad(dry,(0,round(.19*rate)))
                for seconds, level in ((.029,.17),(.061,.088),(.109,.052),(.165,.029)):
                    start = round(seconds*rate)
                    samples[start:start+len(dry)] += level*dry
                pcm = np.rint(np.clip(samples*.91,-.96,.96)*32767).astype('<i2')
            energy = []
            for start in range(0,len(dry),rate//20):
                band = dry[start:start+rate//20]
                rms = np.sqrt(np.mean(band*band))
                energy.append(str(int(rms>.035)))
            cues[identifier] = {"frames":int(np.ceil(len(pcm)*60/rate)), "mouth":"".join(energy)}
            encoded = subprocess.run(['ffmpeg','-nostdin','-loglevel','error','-f','s16le',
                '-ar',str(rate),'-ac','1','-i','pipe:0','-c:a','libvorbis','-q:a','5',
                '-fflags','+bitexact','-flags:a','+bitexact','-f','ogg','pipe:1'],
                input=pcm.tobytes(),stdout=subprocess.PIPE,check=True).stdout
            info = zipfile.ZipInfo(identifier+'.ogg',(2026,1,1,0,0,0))
            pack.writestr(info,encoded)
    (ROOT/'godot/data/entrance_recordings.json').write_text(json.dumps(cues,indent=2)+'\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--model',required=True,type=Path)
    parser.add_argument('--voices',required=True,type=Path)
    parser.add_argument('--output',required=True,type=Path)
    parser.add_argument('--game-bank', action='store_true',help='Build the native guide cast and announcer')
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
    if args.game_bank:
        game_recordings(synth,sheet,args.output)
        return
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
