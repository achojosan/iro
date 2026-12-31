#!/usr/bin/env python3
"""Genera el sonido de «icono aplicado»: dos notas suaves, como los dos trazos del símbolo."""
import math, pathlib, struct, wave

RATE = 48_000
LENGTH = 0.55
# Inicio (s), frecuencia (Hz), volumen. Re5 y La5: una quinta, que suena a cerrado sin llamar la atención.
NOTES = [(0.0, 587.33, 0.62), (0.075, 880.0, 1.0)]
PEAK = 0.16


def note(t, frequency, volume):
    if t < 0:
        return 0.0
    attack = 0.5 - 0.5 * math.cos(math.pi * min(t / 0.008, 1))
    body = math.sin(2 * math.pi * frequency * t) * math.exp(-t * 11)
    shine = 0.12 * math.sin(4 * math.pi * frequency * t) * math.exp(-t * 26)
    return volume * attack * (body + shine)


samples = []
for i in range(int(RATE * LENGTH)):
    t = i / RATE
    fade = min(1, (LENGTH - t) / 0.08)
    samples.append(fade * sum(note(t - start, f, v) for start, f, v in NOTES))

top = max(map(abs, samples))
out = pathlib.Path(__file__).parent.parent / "App/Recursos/Sonidos/aplicado.wav"
with wave.open(str(out), "wb") as file:
    file.setnchannels(1)
    file.setsampwidth(2)
    file.setframerate(RATE)
    file.writeframes(b"".join(struct.pack("<h", round(s / top * PEAK * 32767)) for s in samples))
