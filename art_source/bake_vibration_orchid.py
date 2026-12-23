"""Bake the three 兰花草 clips with the existing motor oscillator."""
from bake_vibration_frog import bake

# Two phrases at 80 bpm. Hold selected notes longer on the middle setting.
STEPS = [0, 2, 6, 8, 10, 14, 16, 20, 22, 24, 26]
INTERVALS = [0, 7, 7, 7, 7, 5, 3, 5, 3, 2, 0]
GATES = [
    [294, 470, 300, 300, 460, 276, 464, 279, 300, 309, 658],
    [312, 665, 309, 325, 643, 272, 480, 288, 320, 305, 672],
    [245, 443, 233, 238, 450, 250, 432, 234, 256, 290, 608],
]

if __name__ == '__main__':
    for tier, root in enumerate([45, 51, 59]):
        score = []
        for step, interval, gate in zip(STEPS, INTERVALS, GATES[tier], strict=True):
            start = round(step * 187.5)
            score.append((start, start + gate, root + interval))
        bake('abc'[tier] + '16.wav', score, (tier + 1) * 12)
