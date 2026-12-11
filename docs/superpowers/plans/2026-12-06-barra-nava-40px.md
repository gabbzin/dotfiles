# Barra do Nava com 40 px — plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a barra do topo do Nava passa a ter a mesma altura da default (40 px), deixando o Clawd da barra maior.

**Architecture:** o `contentHeight` do `BarWrapper` (linha adicionada pelo `topbar.patch`) deixa de ter o caso do Nava e vira `Tokens.sizes.bar.innerWidth` nas duas variantes. O resto (Clawd, zona exclusiva, Control Center, popouts) já segue essa altura.

**Tech Stack:** QML (Caelestia/Quickshell), patch aplicado no build Nix.

**Spec:** `docs/superpowers/specs/2026-12-06-barra-nava-40px-design.md`

## Global Constraints

- Altura da barra do topo: `Tokens.sizes.bar.innerWidth` (40 px) nas duas variantes; nada muda na default.
- Commits e PR em português, Conventional Commits; PR para `epic/nava` em Squash.

## Review Focus

- Hunk do `topbar.patch`: só o conteúdo de linhas `+` muda e a contagem de linhas do hunk continua igual, senão o patch não aplica (o build pega).
- Workspaces centralizadas do Nava (`TopBar.qml:282`) seguem centradas na vertical com a barra mais alta (conferir no print).
- Popouts e Control Center abrem colados na barra nova, sem vão nem sobreposição (conferir no print).

---

### Task 1: altura única da barra do topo

**Files:**
- Modify: `nixos-config/files/caelestia/topbar.patch:23-24` (comentário e `contentHeight`, ambos linhas `+`)
- Modify: `nixos-config/files/caelestia/UiVariant.qml:20` (comentário "barra mais fina")

- [ ] **Step 1:** no `topbar.patch`, trocar o comentário e a expressão por `readonly property int contentHeight: Tokens.sizes.bar.innerWidth`, com comentário dizendo que é a altura dos itens (40 px), igual nas duas variantes. Mesmo número de linhas.
- [ ] **Step 2:** no `UiVariant.qml:20`, tirar "barra mais fina" do comentário do Nava (fica "layout próprio").
- [ ] **Step 3:** `nixos-rebuild build --flake ~/dotfiles/nixos-config` — esperado: `Done.` (o patch aplica).
- [ ] **Step 4:** depois do switch feito pelo Gabriel e reinício do shell: `hyprctl monitors -j` mostra `reserved[1] == 40` no monitor principal, em `ui-variant nava` e em `ui-variant default`; print do topo com o Clawd maior e um popout aberto alinhado.
- [ ] **Step 5:** commit `feat(caelestia): barra do topo do nava com 40 px` (com spec e plano), push e PR para `epic/nava`.
