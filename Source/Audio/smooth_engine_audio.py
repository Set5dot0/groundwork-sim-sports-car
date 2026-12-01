"""Reduce the exhaust rasp in the original synthesized coupe samples."""

import argparse
from pathlib import Path
import wave

import numpy as np


RATE = 44100
# Each RPM layer retains its low engine orders. The higher load layers keep
# more exhaust harmonics so the pitch and tone still open up on acceleration.
ENGINE_CLIPS = {
    "engine_idle.wav": (940, True),
    "engine_mid.wav": (1420, True),
    "engine_high.wav": (1930, True),
    "engine_start.wav": (1150, False),
    "gear_shift.wav": (1000, False),
}


def read_sample(path):
    with wave.open(str(path), "rb") as source:
        if (source.getnchannels(), source.getsampwidth(), source.getframerate()) != (1, 2, RATE):
            raise ValueError(f"{path} must be 44.1 kHz mono PCM16")
        data = source.readframes(source.getnframes())
    return np.frombuffer(data, dtype="<i2").astype(np.float64) / 32768


def smooth_sample(samples, cutoff, looping):
    # Filtering whole loops in the frequency domain keeps the seam periodic.
    # Silence around one-shots gives their transient tails room to settle.
    padding = 0 if looping else round(0.08 * RATE)
    extended = np.pad(samples, padding) if padding else samples
    frequencies = np.fft.rfftfreq(extended.size, 1 / RATE)
    response = 1 / np.sqrt(1 + (frequencies / cutoff) ** 6)
    filtered = np.fft.irfft(np.fft.rfft(extended) * response, n=extended.size)
    if padding:
        filtered = filtered[padding:-padding]
        fade = np.sin(np.linspace(0, np.pi / 2, round(0.009 * RATE))) ** 2
        filtered[:fade.size] *= fade
        filtered[-fade.size:] *= fade[::-1]

    filtered *= np.linalg.norm(samples) / np.linalg.norm(filtered)
    if np.max(np.abs(filtered)) >= 0.99:
        raise ValueError("Filtered clip has insufficient peak headroom")
    return np.rint(filtered * 32768).astype("<i2")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path, help="Original coupe Sound/Audio directory")
    parser.add_argument("output", type=Path, help="Destination for the smoothed engine clips")
    args = parser.parse_args()
    if args.original.resolve() == args.output.resolve():
        parser.error("The destination must be separate from the original clips")
    args.output.mkdir(parents=True, exist_ok=True)
    for name, (cutoff, looping) in ENGINE_CLIPS.items():
        samples = read_sample(args.original / name)
        filtered = smooth_sample(samples, cutoff, looping)
        with wave.open(str(args.output / name), "wb") as target:
            target.setparams((1, 2, RATE, filtered.size, "NONE", "not compressed"))
            target.writeframes(filtered.tobytes())


if __name__ == "__main__":
    main()
