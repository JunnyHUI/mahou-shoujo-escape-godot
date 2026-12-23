"""CC0 field recordings and Foley for the three magic firearms, plus an optional WAV demo."""
from math import exp, tanh
from pathlib import Path
import sys
from bake_hop_preview import RATE, ROOT, band, clip, fade, mix, peak, samples, scale, write

OUT = ROOT / 'factory/audio/field'


def take(name, start, length, rate=1.0, low=100, high=14500):
    path = ROOT / 'art_source/firearm_foley' / name
    return clip(str(path), start, length, rate, low, high)


def mechanism(name, start, length, rate=1.0):
    # Open just before each click, then ease down through the recorded room noise.
    x = take(name, start, length, rate, 155, 9200)
    window = samples(.004)
    levels = []
    for i in range(0, len(x), window):
        frame = x[i:i+window]
        rms = (sum(v*v for v in frame) / len(frame)) ** .5
        levels.append(.09 + .91 * min(1, rms / .032))
    gain = levels[0]
    for i, v in enumerate(x):
        block = i // window
        target = max(levels[block:block+2])
        gain += (target - gain) * (.035 if target > gain else .0024)
        x[i] = v * gain
    return x


def reload_sound(rank, duration):
    # Leave a gap between magazine release, seating and chambering.
    if rank == 1:
        parts = [(0, .60, mechanism('release', 0, .22)),
                 (.24, .80, mechanism('insert', .189, .22, 1.03)),
                 (.51, .90, mechanism('slide', 0, .29, 1.08))]
    elif rank == 2:
        parts = [(0, .76, mechanism('rifle', 0, .30, 1.02)),
                 (.395, .96, mechanism('rifle', .55, .35, 1.03)),
                 (.785, .72, mechanism('rifle', 1.31, .175, 1.04)),
                 (.966, .94, mechanism('rifle', 1.65, .184, 1.01))]
    else:
        parts = [(0, .70, mechanism('rifle', 0, .43, .82)),
                 (.50, .92, mechanism('rifle', .55, .46, .80)),
                 (.987, .70, mechanism('bolt', .46, .32, .91)),
                 (1.317, 1, mechanism('bolt', 1.045, .283, .90))]
    dry = mix(*parts)
    body = band(dry, 115, 720)
    room = band(dry, 200, 4800)
    return master(mix((0, 1, dry), (0, .53, body), (.022, .17, room),
                      (.055, .09, room))[:samples(duration)], 1.85)


def master(x, gain):
    y = fade(band([tanh(z*gain) for z in x], 36, 16500), .00018)
    return scale(y,.92/peak(y))


def decay(signal, hold, seconds):
    return [v * exp(-max(0, i/RATE - hold) / seconds) for i, v in enumerate(signal)]


def gunshot(rank):
    if rank == 1:
        # Close crack and a second .50 AE recording with a stronger room response.
        dry = take('eagle', 0, .50, .94, 38, 16000)
        body = decay(take('eagle_echo', 0, .52, .90, 45, 1150), .035, .105)
        return master(mix((0, 1, dry), (.002, .59, band(dry, 68, 380)),
                          (.004, .36, body), (.033, .18, band(dry, 220, 5400))), 2.65)
    if rank == 2:
        # Leave room for the next shot at 140 ms, without cutting off a single tap.
        dry = decay(take('ak47', 0, .32, 1.01, 38, 16000), .037, .057)
        return master(mix((0, 1, dry), (0, .48, band(dry, 1800, 7200)),
                          (.002, .42, band(dry, 90, 350)), (.027, .14, dry)), 1.66)
    # The pitch-shifted low band lands just behind the muzzle crack.
    crack = decay(take('m2010', 0, .41, .96, 42, 16000), .031, .062)
    boom = take('m40a6', 0, 1.23, .83, 44, 6800)
    bass = decay(take('m40a6', 0, .40, .50, 42, 140), .045, .073)
    blast = mix((0, .87, crack), (.003, 1.05, decay(boom[:samples(.4)], .018, .058)),
                (.005, 1.70, bass))
    # Distant returns lose treble and spread out before the bolt closes.
    wall = band(blast, 95, 3700)
    far = band(wall, 128, 1450)
    return master(mix((0, 1, blast), (.028, .17, wall),
                      (.176, .48, wall), (.213, .17, wall),
                      (.376, .34, far), (.428, .14, far),
                      (.601, .16, far), (.868, .085, far),
                      (.100, .21, decay(boom, .30, .53)),
                      (.53, .43, mechanism('bolt', 0, .55, 1.05)),
                      (1.09, .42, mechanism('bolt', 1.025, .32))), 1.92)


def render(rank, length):
    fired = gunshot(rank)
    loaded = reload_sound(rank,length)
    write(OUT / f'firearm_{rank}.wav',fired)
    write(OUT / f'magazine_{rank}.wav',loaded)
    return fired, loaded


if __name__ == '__main__':
    reel = []
    for rank, duration in enumerate([.80, 1.15, 1.60], 1):
        report, reload = render(rank, duration)
        at = [0,.12,2.55,5.36][rank]
        for i in range([0,2,6,1][rank]):
            reel.append((at+i*[0,.42,.14,0][rank],.75,report))
        reel.append((at+[0,1.05,1.12,1.56][rank],.62,reload))
    if len(sys.argv)>1:
        write(Path(sys.argv[1]),master(mix(*reel),1.0))
