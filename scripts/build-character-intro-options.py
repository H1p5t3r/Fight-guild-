#!/usr/bin/env python3
"""Render the six-page selection book and the timed 18-option foley audition."""
import argparse
import io
import json
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from reportlab.lib.colors import HexColor
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from project_sfx import RATE, ROOT, layer, put, write_wav

ART = ROOT/"art/character-intros"
HEAD = ROOT/"godot/assets/ui/main-event/BarlowCondensed-ExtraBold.ttf"
TEXT = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf")
INK = "#14212a"
PAPER = "#f5ede0"
MUTED = "#42505b"
COLORS = {"Anvil":"#875036","Hammer":"#284a85","Smoke":"#586329",
          "Tapper":"#894524","Shark":"#126579","Fillet":"#8b3539"}
# Keep the approved key drawing, with the separate silhouette thumbnails
# outside the plate. Each option retains its full staff, hands and ground line.
CROPS = {"Anvil":(0,770),"Hammer":(0,790),"Smoke":(0,789),
         "Tapper":(211,908),"Shark":(171,945),"Fillet":(84,924)}
KINDS = ["Personal ritual","On the pitch","The challenge"]
PHASES = ["Set","Accent","Settle"]
DURATION = 3.5
PDF_SIZE = (1024,768)


def plate(fighter, number):
    name = fighter["name"]
    with Image.open(ART/(name.lower()+".webp")) as image:
        top,bottom = CROPS[name]
        return image.crop((number*512+2,top,(number+1)*512-2,bottom)).convert("RGB")


def lines(text, limit, width_of):
    result = []
    for word in text.split():
        if result and width_of(result[-1]+" "+word) <= limit:
            result[-1] += " "+word
        else:
            result.append(word)
    return result


def make_pdf(roster, path):
    pdfmetrics.registerFont(TTFont("Barlow Head",str(HEAD)))
    pdfmetrics.registerFont(TTFont("Body",str(TEXT)))
    doc = canvas.Canvas(str(path),pagesize=PDF_SIZE,pageCompression=1)
    doc.setTitle("Project G | Pre-fight character intros")
    doc.setAuthor("Project G")
    def txt(x,y,text,face,size,color):
        doc.setFont(face,size); doc.setFillColor(HexColor(color)); doc.drawString(x,y,text)
    def block(x,y,text,width,size,color=MUTED):
        for line in lines(text,width,lambda s:pdfmetrics.stringWidth(s,"Body",size)):
            txt(x,y,line,"Body",size,color)
            y -= size*1.36
        return y
    for fighter in roster:
        name = fighter["name"]
        accent = COLORS[name]
        doc.bookmarkPage(name); doc.addOutlineEntry(name,name)
        doc.setFillColor(HexColor(PAPER)); doc.rect(0,0,*PDF_SIZE,stroke=0,fill=1)
        txt(35,737,"PROJECT G   /   PRE-FIGHT CHARACTER INTROS","Barlow Head",15,MUTED)
        txt(35,676,name.upper(),"Barlow Head",65,INK)
        txt(668,721,fighter["guild"].upper(),"Barlow Head",24,accent)
        txt(668,697,"3.5 seconds per entrance","Body",13,INK)
        txt(668,679,"One fighter at a time, before the first scrum","Body",11.2,MUTED)
        doc.setFillColor(HexColor(accent)); doc.rect(35,656,954,3,stroke=0,fill=1)
        for index,opt in enumerate(fighter["options"]):
            x=35+index*322
            img=plate(fighter,index)
            # Use the same field width and ground-line height for a fair comparison.
            scale=min(306/img.width,325/img.height)
            dw,dh=img.width*scale,img.height*scale
            doc.setFillColor(HexColor("#e8ded2"));doc.rect(x,322,306,325,stroke=0,fill=1)
            stream=io.BytesIO();img.save(stream,"JPEG",quality=92);stream.seek(0)
            doc.drawImage(ImageReader(stream),x+(306-dw)/2,322,dw,dh)
            txt(x,300,opt["letter"]+"  /  "+KINDS[index].upper(),"Barlow Head",15,accent)
            txt(x,268,opt["name"],"Barlow Head",35,INK)
            y=242
            for phase,beat in zip(PHASES,opt["beats"]):
                txt(x,y,phase.upper(),"Barlow Head",11,accent)
                y=block(x+43,y,beat,262,12.1,INK)-10
        doc.setStrokeColor(HexColor("#b6aa99"));doc.line(35,59,989,59)
        txt(35,37,"FIRST PICK   "+fighter["pick"],"Barlow Head",16,accent)
        block(142,37,fighter["reason"],840,11.5)
        doc.showPage()
    doc.save()


def intro_audio(fighter, option):
    rng=np.random.default_rng(1273+sum(ord(c) for c in fighter["name"]+option["name"]))
    track=np.zeros((round(DURATION*RATE),2))
    # Stay close to center so the audition works on phones and in either corner.
    for i,(time,source,gain,speed) in enumerate(option["foley"]):
        sample=layer(source,speed,rng)
        pan=.12*np.sin(i*1.3)
        for ch,weight in enumerate((np.sqrt((1-pan)/2),np.sqrt((1+pan)/2))):
            put(track[:,ch],sample,time,gain*weight)
            put(track[:,ch],sample,time+.032,gain*weight*.056)
    return np.tanh(track*.96)*.89


def card(fighter, number, phase):
    canvas_img=Image.new("RGB",(1280,720),PAPER)
    d=ImageDraw.Draw(canvas_img)
    accent=COLORS[fighter["name"]]
    def label(x,y,text,size,color=INK,body=False):
        font=ImageFont.truetype(str(TEXT if body else HEAD),size)
        d.text((x,y),text,font=font,fill=color,anchor="lt")
        return font
    key=plate(fighter,number)
    key.thumbnail((550,679),Image.Resampling.LANCZOS)
    d.rectangle((0,0,550,719),fill="#e7ddd2")
    canvas_img.paste(key,((550-key.width)//2,700-key.height))
    d.rectangle((550,0,557,719),fill=accent)
    x=597
    opt=fighter["options"][number]
    label(x,40,"PROJECT G   /   PRE-FIGHT INTRO",24,MUTED)
    label(x,91,fighter["name"].upper(),83)
    label(x,188,opt["letter"]+"   /   "+KINDS[number].upper(),27,accent)
    label(x,239,opt["name"],58)
    d.line((x,324,1235,324),fill="#bfafa0",width=2)
    label(x,370,PHASES[phase].upper(),26,accent)
    font=ImageFont.truetype(str(TEXT),30)
    y=427
    for line in lines(opt["beats"][phase],625,font.getlength):
        label(x,y,line,30,INK,True); y+=43
    for i,title in enumerate(PHASES):
        left=x+i*214
        d.rectangle((left,648,left+190,654),fill=accent if i==phase else "#c9bdaf")
        label(left,671,title,20,INK if i==phase else MUTED)
    return canvas_img


def make_movie(roster, path):
    with tempfile.TemporaryDirectory() as folder:
        temp=Path(folder)
        audio=[]; sequence=[]; chapters=[";FFMETADATA1"]; index=0
        for fighter in roster:
            start=index*3500
            chapters+=["[CHAPTER]","TIMEBASE=1/1000",f"START={start}",f"END={start+10500}","title="+fighter["name"]]
            for pos,opt in enumerate(fighter["options"]):
                audio.append(intro_audio(fighter,opt))
                for phase,seconds in enumerate((.90,1.30,1.30)):
                    file=temp/f"{index:02d}-{phase}.png"
                    card(fighter,pos,phase).save(file)
                    sequence += [f"file '{file.name}'",f"duration {seconds}"]
                index+=1
        sequence.append(f"file '{file.name}'")
        (temp/"cards.txt").write_text("\n".join(sequence)+"\n")
        (temp/"chapters.txt").write_text("\n".join(chapters)+"\n")
        write_wav(temp/"sketches.wav",np.concatenate(audio))
        subprocess.run(["ffmpeg","-nostdin","-hide_banner","-loglevel","error","-y","-f","concat","-safe","0",
                        "-i",str(temp/"cards.txt"),"-i",str(temp/"sketches.wav"),"-i",str(temp/"chapters.txt"),
                        "-map","0:v","-map","1:a","-map_chapters","2","-t",str(index*DURATION),
                        "-vf","fps=30","-c:v","libx264","-threads","4","-preset","veryfast","-crf","19","-pix_fmt","yuv420p",
                        "-c:a","aac","-b:a","192k","-movflags","+faststart",str(path)],check=True)


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=ROOT/"exports")
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    cast=json.loads((ART/"options.json").read_text())
    make_pdf(cast,args.output/"Project-G-Character-Intro-Options.pdf")
    make_movie(cast,args.output/"Project-G-Intro-Sound-Sketches.mp4")
