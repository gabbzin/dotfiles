# Carga completa Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Tile no Control Center que sobe o limite de carga para 100% e volta ao limite do Nix ao tirar da tomada.

**Architecture:** Um script (`battery-full-charge`) concentra a escrita nos limiares do `thinkpad_acpi`; o Nix o instala, libera os dois arquivos ao `wheel` no boot e o chama do udev ao desconectar o AC; o QML só chama o script.

**Tech Stack:** bash, NixOS (systemd, udev), QML (Caelestia).

**Spec:** `docs/superpowers/specs/2026-12-02-carga-completa-design.md`

## Global Constraints
- Commits e PR em português, Conventional Commits; PR `feat(caelestia): #38 carga completa no control center` para a `epic/nava`.
- Não commitar a mudança de hibernação já pendente na `hardware.nix` (é do Gabriel, fora do escopo).
- Validar com `nixos-rebuild build --flake ~/dotfiles/nixos-config`.

## Review Focus
- Ordem de escrita: o kernel recusa início > fim; `on` e `off` têm de funcionar a partir de qualquer estado (75/80, 99/100).
- udev roda com PATH mínimo: o script não pode depender de comandos externos.
- Script falhando (sem permissão, sem BAT0): sai com erro, sem estado parcial silencioso; o tile some.

---

### Task 1: script `battery-full-charge`

**Files:**
- Create: `nixos-config/files/battery/battery-full-charge.sh`
- Test: `nixos-config/files/battery/tests/battery-full-charge.test.sh`

**Interfaces:**
- Produces: `battery-full-charge on|off|status`; env `CHARGE_LIMIT`, `CHARGE_START` (obrigatórias), `BATTERY_SYSFS` (padrão `/sys/class/power_supply/BAT0`). `status` imprime `on <fim>`/`off <fim>`.

- [ ] Teste (sysfs falso que recusa início > fim, como o kernel): `on` a partir de 75/80 → 99/100; `off` a partir de 99/100 → 75/80; `status` → `off 80` / `on 100`; argumento inválido → exit 2; arquivo ausente → exit ≠ 0.
- [ ] Rodar: `bash nixos-config/files/battery/tests/battery-full-charge.test.sh` → FAIL (script não existe).
- [ ] Implementar só com builtins do bash (`read`, `printf`, redirecionamento).
- [ ] Rodar o teste → PASS. Commit.

### Task 2: Nix (pacote, permissão no boot, udev)

**Files:** Modify `nixos-config/modules/system/hardware.nix` (bloco do limite de carga).

- [ ] `writeShellApplication` com `CHARGE_LIMIT`/`CHARGE_START` embutidos; em `environment.systemPackages`.
- [ ] Serviço do boot: `chgrp wheel` + `chmod g+w` nos dois arquivos, depois `battery-full-charge off`.
- [ ] `services.udev.extraRules`: `SUBSYSTEM=="power_supply", KERNEL=="AC", ACTION=="change", ATTR{online}=="0", RUN+="<script> off"`.
- [ ] `nixos-rebuild build` → OK. Commit só desses trechos (índice montado a partir do HEAD).

### Task 3: tile no Control Center

**Files:** Modify `nixos-config/files/caelestia/ControlCenter.qml`.

- [ ] `Tile` "Carga completa" no grid; `Process` de `status` (ao abrir, após alternar, em `UPower.onBatteryChanged`) e de `on`/`off`.
- [ ] Some sem bateria ou se o `status` falhar.
- [ ] Build do pacote do shell; teste ao vivo pelo Gabriel após `up`. Commit, push, PR.
