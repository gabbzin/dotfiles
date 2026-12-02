# Carga completa (100%) no Control Center — design (#38)

## Intenção
O limite de carga do ThinkPad (75/80) protege a bateria, mas às vezes o Gabriel precisa sair com
100%. Hoje isso exige trocar o Nix e fazer rebuild. Quer um botão, sem senha, que não fique
esquecido ligado.

## Objetivos
- Tile "Carga completa" no Control Center (Super + C) que sobe o limite para 100% na hora.
- Volta sozinho ao limite do Nix quando o carregador é desconectado, mesmo com o shell fechado.
- O tile reflete o estado real (inclusive depois da volta automática).

## Não objetivos
- Escolher outros valores pela interface (o limite padrão continua no Nix, `chargeLimit`).
- Funcionar fora do ThinkPad (`thinkpad_acpi`) ou na variante default (o Control Center é do Nava).

## Abordagens
- **Escolhida: volta ao tirar da tomada.** Liga, carrega, desconecta → limite volta. Evita o risco
  de esquecer ligado, que é justamente o que o limite previne.
- Fica até desligar ou reiniciar: mais controle, mas fácil de esquecer por semanas. Descartada.

Permissão sem senha:
- **Escolhida:** o serviço `battery-charge-limit` (root, no boot) dá `chgrp wheel` + `g+w` só nos
  dois arquivos de limiar. Nada além deles fica gravável.
- Polkit + unidades systemd: mais peças para o mesmo resultado.
- Regra udev no `add` da BAT0: os arquivos de limiar do `thinkpad_acpi` podem nascer depois do
  evento; o serviço do boot já é tardio por isso.

## Desenho
- `battery-full-charge on|off|status` (script; limite e início do Nix embutidos).
  - `on`: fim = 100, depois início = 99 (sobe o fim primeiro; o kernel recusa início > fim).
  - `off`: início = `chargeStart`, depois fim = `chargeLimit` (desce o início primeiro).
  - `status`: imprime `on <fim>` se o fim é 100, senão `off <fim>`.
  - Início 99 no modo cheio: com o início em 75, uma bateria em 85% não voltaria a carregar.
- Boot: o serviço chama `battery-full-charge off` (no lugar dos `echo`) e libera os arquivos.
- udev: `ACTION=="change"`, `KERNEL=="AC"`, `ATTR{online}=="0"` → `battery-full-charge off` (root).
- QML: `Tile` novo no `ControlCenter.qml`; lê `status` ao abrir o painel, depois de alternar e
  quando `UPower.onBattery` muda. Some se não houver bateria ou o `status` falhar.

## Escolhas deixadas ao implementador
- Ícone e textos do tile ("Até 100%" / "Limite em 80%").
