"""clawd-gifs: baixa os GIFs do Clawd do clawd-pet e prepara para o shell (Claude na dock e na barra).

Os GIFs do README do clawd-pet (github.com/ItzSkyeYT/clawd-pet, docs/media) têm fundo bege sólido e
um chão escuro. Aqui cada quadro perde o chão (faixa de cor única no rodapé), o fundo vira
transparente (cor do canto de cada quadro: o `startled` pisca o fundo em azul) e todos os GIFs são
recortados na MESMA caixa (a união do conteúdo de todos). Caixa igual = o Clawd tem o mesmo tamanho e
posição em todos os estados, sem pular quando o estado troca.

A arte é do clawd-pet (all rights reserved) e o Clawd é da Anthropic: os GIFs ficam só na máquina
(~/gifs/clawd), fora do repositório. Este script não contém arte nenhuma.

Uso: clawd-gifs [destino] [--from DIR_LOCAL]
"""

import argparse
import io
import os
import sys
import urllib.request

from PIL import Image, ImageSequence

BASE_URL = "https://raw.githubusercontent.com/ItzSkyeYT/clawd-pet/main/docs/media"
# Os usados pelos estados do caelestia.nix, mais alguns para trocar à vontade.
NAMES = [
    "idle", "work", "work_read", "work_search", "attention", "celebrate", "startled", "sleep",
    "wave", "dance",
]
# Fora de propósito: o `yawn` estica os braços até as bordas do quadro, e a caixa comum ficaria do
# tamanho do quadro inteiro (o Clawd encolheria em todos os estados).


def fetch(name, local_dir):
    if local_dir:
        path = os.path.join(local_dir, f"{name}.gif")
        if not os.path.exists(path):
            return None
        with open(path, "rb") as f:
            return f.read()
    try:
        with urllib.request.urlopen(f"{BASE_URL}/{name}.gif", timeout=30) as r:
            return r.read()
    except Exception as e:  # um GIF que sumiu do repositório não derruba os outros
        print(f"aviso: {name}.gif não baixou ({e})", file=sys.stderr)
        return None


def floor_top(frame):
    """Primeira linha do chão (faixa no rodapé com a cor do canto de baixo); a altura toda se não houver.

    Conta como chão a linha com 80% ou mais nessa cor: a lupa e as faíscas encostam no chão e
    quebrariam uma comparação exata (sobraria uma tira de chão no quadro)."""
    w, h = frame.size
    px = frame.load()
    colour = px[0, h - 1]
    y = h
    while y > 0 and sum(px[x, y - 1] == colour for x in range(w)) >= 0.8 * w:
        y -= 1
    # Uma "faixa" que ocupa o quadro inteiro não é chão.
    return h if y == 0 else y


def clean(data):
    """Quadros RGBA sem chão e com o fundo transparente, e a duração de cada um."""
    im = Image.open(io.BytesIO(data))
    frames, durations = [], []
    for fr in ImageSequence.Iterator(im):
        rgb = fr.convert("RGB")
        rgb = rgb.crop((0, 0, rgb.width, floor_top(rgb)))
        bg = rgb.getpixel((0, 0))
        rgba = rgb.convert("RGBA")
        px = rgba.load()
        for y in range(rgba.height):
            for x in range(rgba.width):
                if px[x, y][:3] == bg:
                    px[x, y] = (0, 0, 0, 0)
        frames.append(rgba)
        durations.append(fr.info.get("duration", 100))
    return frames, durations


def union_box(boxes):
    boxes = [b for b in boxes if b]
    if not boxes:
        return None
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


def main():
    ap = argparse.ArgumentParser(prog="clawd-gifs", description=__doc__.splitlines()[0])
    ap.add_argument("dest", nargs="?", default=os.path.expanduser("~/gifs/clawd"))
    ap.add_argument("--from", dest="local", help="pasta com os GIFs originais (em vez de baixar)")
    args = ap.parse_args()

    gifs = {}
    for name in NAMES:
        data = fetch(name, args.local)
        if data:
            gifs[name] = clean(data)
    if not gifs:
        sys.exit("nenhum GIF encontrado")

    # Mesma caixa para todos (com 1 px de folga), alinhada embaixo, onde ficava o chão.
    box = union_box([f.getbbox() for frames, _ in gifs.values() for f in frames])
    height = max(f.height for frames, _ in gifs.values() for f in frames)
    width = max(f.width for frames, _ in gifs.values() for f in frames)
    box = (max(box[0] - 1, 0), max(box[1] - 1, 0), min(box[2] + 1, width), height)

    os.makedirs(args.dest, exist_ok=True)
    for name, (frames, durations) in gifs.items():
        out = [f.crop(box) for f in frames]
        path = os.path.join(args.dest, f"{name}.gif")
        # disposal=2: cada quadro limpa o anterior (sem isso os quadros transparentes se acumulam).
        out[0].save(path, save_all=True, append_images=out[1:], duration=durations, loop=0, disposal=2, optimize=False)
        print(f"{path} ({len(out)} quadros)")
    print(f"caixa: {box[2] - box[0]}x{box[3] - box[1]} px")


if __name__ == "__main__":
    main()
