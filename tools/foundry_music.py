"""Render two original, seamless 8-bar chiptune cues. Requires numpy and ffmpeg."""
from pathlib import Path
import subprocess
import numpy as np

DEST = Path(__file__).resolve().parents[1] / 'prototype/assets/foundry'
RATE = 32000

def render(name, tempo, roots, phrases):
    step = round(RATE * 15 / tempo)
    audio = np.zeros(128 * step)
    rng = np.random.default_rng(47)

    def note(at, key, length, level, voice):
        t = np.arange(round(step * length)) / RATE
        f = 440 * 2 ** ((key - 69) / 12)
        phase = 2 * np.pi * f * t
        if voice == 'pulse':
            wave = sum(np.sin(k * phase) / k for k in (1, 3, 5, 7))
        elif voice == 'kick':
            wave = np.sin(2*np.pi*(50*t + 3*(1-np.exp(-40*t))))*np.exp(-19*t)
        elif voice == 'hat':
            wave = rng.standard_normal(len(t))*np.exp(-65*t)
        elif voice == 'snare':
            wave = (rng.standard_normal(len(t))*.55+np.sin(phase)*.5)*np.exp(-24*t)
        else:
            wave = np.sin(phase)+.3*np.sin(2*phase)+.15*np.sin(3*phase)
        envelope = np.minimum(1, t*320)*np.minimum(1, (t[-1]-t)*75)
        sound = wave * level * envelope * np.exp(-t*2.4)
        audio[(np.arange(len(t)) + at*step) % len(audio)] += sound

    for bar, root in enumerate(roots):
        start = bar * 16
        for i in range(0, 16, 2):
            note(start+i, root + [0,12,0,7,0,12,7,12][i//2], 1.7, .22, 'bass')
            note(start+i, 30, .55, .058 if i%4 else .034, 'hat')
        for i in [0,6,8,11] if tempo>145 else [0,6,10]:
            note(start+i, 40, 2, .34, 'kick')
        for i in [4,12]:
            note(start+i, 55, 1.9, .2, 'snare')
        for i, key, length in phrases[bar%4]:
            note(start+i, key, length, .13, 'pulse')
            note(start+i+3, key-12, length, .042, 'pulse')
        if bar >= 4:
            for i in range(1,16,2):
                note(start+i, root+24+[0,7,12,7][i//2%4],.85,.063,'pulse')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(RATE),
                    '-ac','1','-i','-','-c:a','libvorbis','-q:a','5',str(DEST/(name+'.ogg'))],
                   input=audio.astype('<f4').tobytes(),check=True)

if __name__ == '__main__':
    render('shift',132,[38,34,41,36,38,34,41,36],[
        [(0,69,3),(4,72,1.5),(6,74,4),(12,77,2),(14,76,1.5)],
        [(0,74,4),(6,69,2),(8,65,3),(12,67,3)],
        [(0,69,2),(3,72,2),(6,77,4),(10,76,2),(13,72,2)],
        [(0,67,3),(4,64,2),(7,67,2),(10,69,4)]])
    render('overload',160,[38,38,39,36,38,41,39,33],[
        [(0,74,1.5),(3,69,1.5),(6,74,1.5),(8,77,3),(12,76,2)],
        [(0,74,2),(4,81,3),(8,79,1.5),(10,77,2),(14,72,1.5)],
        [(0,75,2),(3,70,1.5),(6,75,2),(10,79,2),(13,82,2)],
        [(0,81,3),(4,76,2),(6,72,3),(10,69,2),(14,73,1.5)]])
