"""Render DEADSHIFT's original effects using only oscillators and seeded noise."""

from array import array
from math import exp, sin, tau
from pathlib import Path
from random import Random
import sys
import wave

RATE = 44100
DEST = Path(__file__).resolve().parents[1] / "assets" / "audio"


def tone(t, frequency, decay, start=0.0):
    t -= start
    if t < 0:
        return 0.0
    return sin(tau * frequency * t) * exp(-t / decay) * min(1.0, t / 0.001)


def render(name, length, peak, voice):
    rng = Random(name)
    frames = int(length * RATE)
    previous = low = 0.0
    values = []
    for index in range(frames):
        t = index / RATE
        white = rng.uniform(-1, 1)
        low += 0.16 * (white - low)
        values.append(voice(t, low, white - previous) * min(1, t / 0.001, (length - t) / 0.018))
        previous = white
    scale = 32767 * peak / max(map(abs, values))
    samples = array("h", (round(value * scale) for value in values))
    if sys.byteorder != "little":
        samples.byteswap()
    with wave.open(str(DEST / f"{name}.wav"), "wb") as track:
        track.setparams((1, 2, RATE, frames, "NONE", "not compressed"))
        track.writeframes(samples.tobytes())


def main():
    DEST.mkdir(parents=True, exist_ok=True)
    render("menu_tap", .105, .26, lambda t, low, high:
           .48*tone(t, 318, .019) + .20*tone(t, 1260, .011) + .15*high*exp(-t/.010))
    render("cup_slide", .155, .31, lambda t, low, high:
           .63*tone(t, 190, .024, .062) + .20*tone(t, 740, .022, .062)
           + .18*low*exp(-t/.046) + .10*high*exp(-t/.025))
    render("pick_bell", .320, .34, lambda t, low, high:
           .64*tone(t, 610, .064) + .19*tone(t, 1574, .037) + .07*tone(t, 2326, .029))
    render("live_reveal", .405, .36, lambda t, low, high:
           .58*tone(t, 492, .065) + .37*tone(t, 737, .075, .075) + .16*tone(t, 1670, .052, .075))
    render("dud_reveal", .220, .30, lambda t, low, high:
           .60*tone(t, 232, .041) + .16*tone(t, 567, .031) + .13*low*exp(-t/.032))
    render("misfire", .175, .55, lambda t, low, high:
           .45*tone(t, 265, .019) + .22*tone(t, 1217, .014)
           + .21*high*exp(-t/.009)
           + .68*tone(t, 163, .026, .041) + .31*tone(t, 688, .035, .041)
           + .18*tone(t, 1721, .017, .041)
           + .33*low*exp(-(t-.041)/.021)*(t >= .041))
    render("duel_strike", .430, .63, lambda t, low, high:
           .50*low*exp(-t/.062) + .35*high*exp(-t/.016) + .45*tone(t, 94, .076)
           + .18*tone(t, 176, .056) + .09*tone(t, 628, .075, .045))


if __name__ == "__main__":
    main()
