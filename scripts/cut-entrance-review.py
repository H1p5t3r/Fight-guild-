#!/usr/bin/env python3
"""Cut menu/loading intervals from the native movie and name its match chapters."""
import argparse
import re
import subprocess
import tempfile
from pathlib import Path


def cut(movie, log, output):
    events = re.findall(r'^PITCH_(START|END) (\d+),(\d+) (\d+)', log.read_text(), flags=re.M)
    if not events or len(events)%2:
        raise ValueError('A complete recording needs a start and end for every pair.')
    names = ('Anvil','Hammer','Smoke','Tapper','Shark','Fillet')
    chapters = [';FFMETADATA1']
    filters = []
    streams = []
    elapsed = 0
    boundaries = []
    for index in range(len(events)//2):
        a,b = events[2*index:2*index+2]
        if a[0]!='START' or b[0]!='END' or a[1:3]!=b[1:3]:
            raise ValueError(f'Unpaired native event {a} / {b}')
        start,stop = int(a[3]),int(b[3])
        if stop<=start: raise ValueError('Empty recorded entrance')
        settings = f'trim=start_frame={start}:end_frame={stop},setpts=PTS-STARTPTS'
        filters.append(f'[0:v]{settings}[v{index}]')
        filters.append(f'[0:a]atrim=start={start/60:.9f}:end={stop/60:.9f},asetpts=PTS-STARTPTS[a{index}]')
        streams.append(f'[v{index}][a{index}]')
        boundaries.append(f'{elapsed/60:.7f}')
        duration = stop-start
        title = f'{names[int(a[1])]} vs {names[int(a[2])]}'
        chapters += ['[CHAPTER]','TIMEBASE=1/60',f'START={elapsed}',f'END={elapsed+duration}',f'title={title}']
        elapsed += duration
    filters.append(''.join(streams)+f'concat=n={len(streams)}:v=1:a=1[v][a]')
    filters.append('[v]scale=1280:720:flags=lanczos,setsar=1,settb=1/60,setpts=N[out]')
    with tempfile.TemporaryDirectory() as folder:
        meta = Path(folder)/'chapters.txt'
        meta.write_text('\n'.join(chapters)+'\n')
        subprocess.run(['ffmpeg','-nostdin','-loglevel','error','-y','-i',str(movie),'-i',str(meta),
                        '-filter_complex_threads','2','-filter_complex',';'.join(filters),
                        '-map','[out]','-map','[a]','-map_chapters','1','-c:v','libx264',
                        '-threads','4','-preset','medium','-crf','17','-pix_fmt','yuv420p',
                        '-r','60','-fps_mode','cfr','-video_track_timescale','60000',
                        '-force_key_frames',','.join(boundaries),'-c:a','aac','-b:a','192k',
                        '-metadata','title=Project G — Pre-fight entrances',
                        '-metadata:s:a:0','handler_name=Native game mix','-movflags','+faststart',str(output)],check=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('movie','log','output'): parser.add_argument(name,type=Path)
    args=parser.parse_args()
    cut(args.movie,args.log,args.output)
