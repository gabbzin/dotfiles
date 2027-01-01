# Acabamento da barra do topo: plano

**Goal:** aplicar o desenho de `docs/superpowers/specs/2027-01-01-barra-acabamento-design.md`.

**Tech Stack:** QML (Quickshell / Caelestia), Nix (home-manager).

Arquivos em `nixos-config/files/caelestia/`; instalação em `nixos-config/home/gab/caelestia.nix`.

- [x] `BarPill.qml` (novo, vai para `modules/bar/components/`): `StyledRect` com a cor, o raio e a altura
      (70% da barra) da pílula.
- [x] `TopWorkspaces.qml`: raiz vira `BarPill`; vazia = transparente com borda.
- [x] `BatteryStatus.qml`: linha com `Icons.getBatteryIcon(percent, charging)` e a porcentagem.
- [x] `TopBar.qml`: cores neutras, `statusRow` dentro de uma `BarPill`, relógio em dois textos.
- [x] `caelestia.nix`: copiar o `BarPill.qml`; logo em `m3onSurface` (`OsIcon.qml` é do upstream).
- [x] `nix build` do sistema e foto da barra isolada, antes e depois, em `nava` e `default`,
      carregando, descarregando e com bateria baixa.
- [ ] Depois do switch: popouts de rede, bluetooth e bateria abrem centrados no ícone; música com ondas;
      bandeja.
