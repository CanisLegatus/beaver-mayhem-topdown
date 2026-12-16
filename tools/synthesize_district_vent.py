"""Bake the original CC0 district hangar bed (no sampled components)."""
from pathlib import Path
import subprocess
import numpy as np
from scipy import signal

RATE = 22050
SECONDS = 61
DEST = Path("assets/audio/district/hangar.ogg")


def resonant(periodic, hz, width):
    sos = signal.butter(2, [hz-width, hz+width], btype="bandpass", fs=RATE, output="sos")
    # Run the filter to its periodic steady state before selecting the loop.
    return signal.sosfilt(sos, np.tile(periodic, 2))[len(periodic):]


def gain(y, db):
    return y * 10**(db/20) / np.sqrt(np.mean(y*y))


def main():
    rng=np.random.default_rng(94)
    t=np.arange(SECONDS*RATE)/RATE
    noise=rng.normal(0,1,len(t))
    # Pulse lengths close exactly over this loop. No beeps, musical voices,
    # alarms or soundtrack. Broad air outranks the low motor resonance.
    flow=(.84 + .105*np.sin(2*np.pi*3*t/SECONDS) + .05*np.cos(2*np.pi*7*t/SECONDS))
    slow_phase=2*np.pi*3*t/SECONDS
    space=gain(resonant(noise,660,392),-24)
    mesh=gain(resonant(noise,1260,540),-31)
    hum=sum(resonant(noise,h,w)*m for h,w,m in [(147,21,1.),(311,32,.57),(444,32,.25)])
    motor=(.7+.105*np.cos(slow_phase+.2)+.05*np.sin(2*np.pi*9*t/SECONDS))*gain(hum,-27)
    relay=(np.sin(2*np.pi*147.0*t+.07*np.sin(slow_phase))*.017+
           np.sin(2*np.pi*311.0*t+.11*np.cos(slow_phase))*.010)
    y=(space+mesh)*flow+motor+relay
    # A distant shell reflection (< -26 dB), so no extra runtime voice.
    y+=np.roll(y,int(.079*RATE))*.036+np.roll(y,int(.139*RATE))*.021
    y=gain(.28*np.tanh(y/.28),-21.3)
    DEST.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(RATE),"-ac","1","-i","-",
                    "-c:a","libvorbis","-q:a","1",str(DEST)],input=y.astype("<f4").tobytes(),check=True)


if __name__=="__main__":
    main()
