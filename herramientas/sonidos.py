"""Genera los efectos de sonido del juego como WAV 16-bit mono a 22050 Hz.
El salto es un «¡hup!» con soplo de aire (voz + soplo), no un bip de 8 bits.
Sin dependencias externas. (La música son pistas de Kevin MacLeod, ver
sonidos/CREDITOS.txt.)

Versión 3D (Ahuacaty Run): añade nacho, corona, golpe, fragil, rebote,
trampolin, viento, puerta_rota, bumper, rodillo, hielo, quemadura, fuego,
chispa, tic, disparo, fuego_artificial, pitido, galleta y oleada."""
import math, random, struct, wave, os

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sonidos")
os.makedirs(OUT, exist_ok=True)
random.seed(7)

def nota(n):
    """Nombre tipo 'C5' -> Hz."""
    idx = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[n[0]]
    i = 1
    if n[1] in "#b":
        idx += 1 if n[1] == "#" else -1
        i = 2
    octava = int(n[i:])
    return 440.0 * 2 ** ((idx - 9) / 12 + (octava - 4))

def osc(tipo, fase):
    f = fase % 1.0
    if tipo == "sq":
        return 1.0 if f < 0.5 else -1.0
    if tipo == "sq25":  # pulso 25 %
        return 1.0 if f < 0.25 else -1.0
    if tipo == "tri":
        return 4 * abs(f - 0.5) - 1
    if tipo == "saw":
        return 2 * f - 1
    return math.sin(2 * math.pi * f)

def tono(dur, f0, f1=None, tipo="sq", vol=0.5, ataque=0.004, caida=None, vibrato=0.0):
    """Tono con barrido exponencial f0->f1 y envolvente (ataque + caída exponencial)."""
    n = int(dur * SR)
    f1 = f0 if f1 is None else f1
    out = []
    fase = 0.0
    for i in range(n):
        t = i / SR
        u = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** u
        if vibrato:
            f *= 1 + vibrato * math.sin(2 * math.pi * 6 * t)
        fase += f / SR
        env = min(1.0, t / ataque) if ataque > 0 else 1.0
        if caida:
            env *= math.exp(-t / caida)
        else:
            env *= 1 - u  # lineal hasta 0
        out.append(osc(tipo, fase) * env * vol)
    return out

def ruido(dur, vol=0.4, caida=0.05, suavizado=1):
    n = int(dur * SR)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / SR
        v = random.uniform(-1, 1)
        if suavizado > 1:  # filtro paso bajo tosco
            v = prev + (v - prev) / suavizado
            prev = v
        out.append(v * math.exp(-t / caida) * vol)
    return out

def silencio(dur):
    return [0.0] * int(dur * SR)

def mezclar(*pistas):
    n = max(len(p) for p in pistas)
    out = [0.0] * n
    for p in pistas:
        for i, v in enumerate(p):
            out[i] += v
    return out

def concatenar(*pistas):
    out = []
    for p in pistas:
        out.extend(p)
    return out

def guardar(nombre, muestras, pico=0.85):
    m = max(1e-9, max(abs(v) for v in muestras))
    g = pico / m
    datos = struct.pack("<%dh" % len(muestras), *[int(max(-1, min(1, v * g)) * 32767) for v in muestras])
    with wave.open(f"{OUT}/{nombre}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(datos)
    print(f"{nombre}.wav  {len(muestras)/SR:5.2f} s")

def soplo(dur, f0, f1, q=1.6, vol=0.5, ataque=0.015, caida=0.08):
    """Ruido filtrado por un paso banda cuyo centro barre f0->f1: un «fiu» de aire.
    Filtro biquad (RBJ) recalculado por muestra."""
    n = int(dur * SR)
    out = []
    x1 = x2 = y1 = y2 = 0.0
    for i in range(n):
        t = i / SR
        u = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** u
        w0 = 2 * math.pi * f / SR
        alpha = math.sin(w0) / (2 * q)
        b0, b2 = alpha, -alpha
        a0, a1, a2 = 1 + alpha, -2 * math.cos(w0), 1 - alpha
        x0 = random.uniform(-1, 1)
        y0 = (b0 * x0 + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
        env = min(1.0, t / ataque) * math.exp(-max(0.0, t - ataque) / caida)
        out.append(y0 * env * vol)
    return out
def voz(dur, f0, f1, armonicos=(1.0, 0.45, 0.2, 0.08), vol=0.5, ataque=0.012, caida=0.09):
    """Tono redondo tipo «¡hup!»: senos con pocos armónicos (nada de onda cuadrada),
    barrido f0->f1 con una pequeña caída al final, ataque suave."""
    n = int(dur * SR)
    out = []
    fase = 0.0
    for i in range(n):
        t = i / SR
        u = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** min(1.0, u * 1.35)      # llega arriba pronto...
        f *= 1 - 0.12 * max(0.0, u - 0.6) / 0.4         # ...y se relaja al final
        fase += f / SR
        v = sum(a * math.sin(2 * math.pi * fase * (k + 1)) for k, a in enumerate(armonicos))
        env = min(1.0, t / ataque) * math.exp(-max(0.0, t - ataque) / caida)
        out.append(v * env * vol)
    return out
# ---------- Efectos ----------
# Salto: nada de «bip» de 8 bits. Un empujón grave (el impulso), un «¡hup!»
# redondo que sube y un soplo de aire que se abre hacia arriba.
guardar("saltar", mezclar(
    tono(0.09, 95, 55, "sin", vol=0.7, ataque=0.003, caida=0.035),
    voz(0.22, 175, 330, vol=0.55),
    soplo(0.30, 350, 2600, q=1.4, vol=0.9, ataque=0.02, caida=0.09),
))
guardar("dash", mezclar(ruido(0.2, 0.5, 0.06, suavizado=3), tono(0.2, 900, 180, "saw", vol=0.35, caida=0.08)))
guardar("aterrizar", mezclar(tono(0.12, 110, 40, "sin", vol=0.9, caida=0.05), ruido(0.04, 0.35, 0.012, suavizado=2)))
guardar("moneda", concatenar(tono(0.06, nota("B5"), tipo="sq", vol=0.45, caida=0.2),
                             tono(0.22, nota("E6"), tipo="sq", vol=0.45, caida=0.09)))
guardar("checkpoint", concatenar(*[tono(0.075, nota(n), tipo="tri", vol=0.6, caida=0.2) for n in ("C5", "E5", "G5")],
                                 tono(0.35, nota("C6"), tipo="tri", vol=0.6, caida=0.14)))
guardar("muerte", mezclar(tono(0.7, 420, 55, "sq", vol=0.5, caida=0.35, vibrato=0.04),
                          concatenar(silencio(0.25), ruido(0.45, 0.35, 0.15, suavizado=2))))
guardar("pisoton", mezclar(tono(0.14, 320, 110, "sq25", vol=0.5, caida=0.06), ruido(0.05, 0.3, 0.015, suavizado=2)))
guardar("level_up", concatenar(*[tono(0.065, nota(n), tipo="sq25", vol=0.5, caida=0.25) for n in ("C5", "E5", "G5", "B5", "C6")],
                               mezclar(tono(0.4, nota("E6"), tipo="sq25", vol=0.4, caida=0.16),
                                       tono(0.4, nota("C6"), tipo="tri", vol=0.4, caida=0.16))))
guardar("victoria", concatenar(*[tono(0.13, nota(n), tipo="sq", vol=0.4, caida=0.3) for n in ("C5", "E5", "G5")],
                               tono(0.26, nota("C6"), tipo="sq", vol=0.4, caida=0.3),
                               tono(0.13, nota("G5"), tipo="sq", vol=0.4, caida=0.3),
                               mezclar(tono(0.7, nota("C6"), tipo="sq", vol=0.35, caida=0.3),
                                       tono(0.7, nota("E6"), tipo="tri", vol=0.35, caida=0.3),
                                       tono(0.7, nota("G6"), tipo="tri", vol=0.25, caida=0.3))))
guardar("click", tono(0.04, 1500, 1200, "sq", vol=0.4, caida=0.015))
guardar("pausa", concatenar(tono(0.07, nota("E5"), tipo="tri", vol=0.5, caida=0.2), tono(0.14, nota("C5"), tipo="tri", vol=0.5, caida=0.08)))
guardar("puerta", mezclar(ruido(0.5, 0.4, 0.2, suavizado=6), tono(0.5, 90, 60, "saw", vol=0.3, caida=0.25)))


# ---------- Efectos nuevos de la versión 3D ----------
# Nacho: crujido corto (ruido) con un "tic" agudo encima
guardar("nacho", mezclar(ruido(0.12, 0.5, 0.03, suavizado=2),
                         concatenar(tono(0.05, nota("A5"), tipo="sq25", vol=0.4, caida=0.2),
                                    tono(0.16, nota("E6"), tipo="sq25", vol=0.4, caida=0.07))))
# Corona: arpegio brillante ascendente con cola larga
guardar("corona", concatenar(*[tono(0.07, nota(n), tipo="tri", vol=0.55, caida=0.25) for n in ("E5", "G#5", "B5", "E6")],
                             mezclar(tono(0.6, nota("G#6"), tipo="tri", vol=0.4, caida=0.2),
                                     tono(0.6, nota("B6"), tipo="sin", vol=0.3, caida=0.22, vibrato=0.01))))
# Golpe: impacto grave (barra giratoria / martillo) con un "boing" de rebote
guardar("golpe", mezclar(tono(0.25, 180, 50, "sq", vol=0.6, caida=0.09),
                         ruido(0.08, 0.5, 0.025, suavizado=2),
                         concatenar(silencio(0.05), tono(0.3, 240, 420, "sin", vol=0.35, caida=0.12, vibrato=0.08))))
# Plataforma frágil: crujido que se desmorona
guardar("fragil", mezclar(ruido(0.45, 0.45, 0.18, suavizado=4),
                          tono(0.45, 160, 70, "saw", vol=0.25, caida=0.2, vibrato=0.1)))
# Rebote al pisar a un villano (más alegre que el pisotón)
guardar("rebote", tono(0.22, 300, 900, "sq25", vol=0.45, caida=0.09))

# Trampolín: "boing" que sube
guardar("trampolin", mezclar(tono(0.28, 180, 720, "sin", vol=0.6, caida=0.12),
                             tono(0.28, 360, 1440, "tri", vol=0.25, caida=0.1)))
# Ventilador: ráfaga de aire (ruido suave con subida)
guardar("viento", mezclar(ruido(0.5, 0.35, 0.3, suavizado=5), tono(0.5, 120, 260, "sin", vol=0.15, caida=0.3)))
# Puerta falsa que se rompe: golpe seco + astillas
guardar("puerta_rota", mezclar(tono(0.2, 140, 60, "sq", vol=0.5, caida=0.07), ruido(0.3, 0.5, 0.08, suavizado=2),
                               concatenar(silencio(0.04), ruido(0.15, 0.3, 0.03))))
# Bumper: "tonk" elástico
guardar("bumper", mezclar(tono(0.18, 520, 260, "sin", vol=0.6, caida=0.06), tono(0.18, 1040, 520, "tri", vol=0.2, caida=0.05)))
# Rodillo / dona: golpe grave rodante
guardar("rodillo", mezclar(tono(0.3, 90, 50, "sin", vol=0.7, caida=0.12), ruido(0.12, 0.3, 0.05, suavizado=3)))

# ---------- Efectos de los niveles 3-5 y los minijuegos ----------
# Hielo: crujido agudo y cristalino (carámbano que se suelta, plataforma de hielo)
guardar("hielo", mezclar(ruido(0.25, 0.4, 0.05, suavizado=1),
                         concatenar(*[tono(0.05, f, tipo="sin", vol=0.35, caida=0.03) for f in (2400, 3100, 2700, 3600)])))
# Quemadura: siseo de plancha + "¡ay!" ascendente
guardar("quemadura", mezclar(ruido(0.35, 0.45, 0.12, suavizado=2), tono(0.3, 300, 900, "tri", vol=0.35, caida=0.12)))
# Fuego: rugido grave de llamarada
guardar("fuego", mezclar(ruido(0.6, 0.5, 0.25, suavizado=6), tono(0.6, 70, 110, "saw", vol=0.2, caida=0.3, vibrato=0.2)))
# Chispa: tic-tic de aviso antes de la llamarada
guardar("chispa", concatenar(tono(0.03, 3000, 2600, "sq", vol=0.3, caida=0.01), silencio(0.05),
                             tono(0.03, 3400, 2900, "sq", vol=0.3, caida=0.01), silencio(0.05),
                             tono(0.03, 3000, 2600, "sq", vol=0.3, caida=0.01)))
# Tic: aparición/desaparición de plataforma intermitente
guardar("tic", tono(0.06, 1200, 900, "tri", vol=0.4, caida=0.03))
# Disparo del cañón: golpe sordo + soplo
guardar("disparo", mezclar(tono(0.18, 150, 60, "sin", vol=0.7, caida=0.07), ruido(0.22, 0.4, 0.07, suavizado=3)))
# Fuego artificial: silbido ascendente + estallido lejano
guardar("fuego_artificial", concatenar(tono(0.45, 500, 1400, "sin", vol=0.18, caida=0.5),
                                       mezclar(tono(0.4, 120, 50, "sin", vol=0.5, caida=0.12), ruido(0.5, 0.4, 0.14, suavizado=3))))
# Cuenta atrás: pitido corto, y el final más agudo y largo
guardar("pitido", tono(0.12, nota("A5"), tipo="sq25", vol=0.45, caida=0.1))
guardar("pitido_final", tono(0.5, nota("E6"), tipo="sq25", vol=0.45, caida=0.3))
# Galleta: crujido seco de galleta que se rompe
guardar("galleta", mezclar(ruido(0.18, 0.5, 0.04, suavizado=2), tono(0.1, 420, 180, "sq25", vol=0.3, caida=0.05)))
# Oleada: aviso de que llegan más chiles
guardar("oleada", concatenar(*[tono(0.09, nota(n), tipo="sq", vol=0.4, caida=0.2) for n in ("E4", "G4", "B4", "E5")]))

# La música son pistas de Kevin MacLeod (incompetech.com, CC BY 4.0), ver sonidos/CREDITOS.txt.
