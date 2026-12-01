# Fluxo Git, épicos e releases

Vale pra mim e pra qualquer agente que mexer neste repo. É o mesmo fluxo do
[axon](https://github.com/gabbzin/axon/blob/main/docs/fluxo-git-e-releases.md), adaptado: aqui não tem
CI de testes nem Husky. A validação é o `nixos-rebuild build` local.

## 1. Resumo em 30 segundos

1. Trabalho novo sai da **`developer`** numa branch `feat/*`, `fix/*`, `refactor/*` ou `chore/*` e volta
   para ela por PR, em **Squash**.
2. O **título do PR** vira o commit na `developer`, então precisa seguir
   [Conventional Commits](#4-conventional-commits-e-títulos-de-pr). O hook `.githooks/commit-msg` (local)
   e o check `PR Title` (CI) garantem isso.
3. Uma iniciativa grande, feita de vários PRs que não podem entrar pela metade, usa uma branch
   **`epic/*`** ([seção 3](#3-branches-de-épico-epic)).
4. A cada push na `developer`, o workflow `promote` abre ou atualiza o PR
   **`chore: promove developer para main`**, com o resumo por categoria e a **prévia da próxima versão**.
   Ele **não** mergeia sozinho.
5. Depois de testar a `developer` na máquina (`up`), faço o **Merge commit** da promoção na `main`. O
   workflow `release` cria a **tag SemVer**, publica o **GitHub Release** e **fecha as issues** entregues.
6. Para algo quebrado que não pode esperar a promoção, uso uma **`hotfix/*`** a partir da `main`
   ([seção 5](#5-hotfix)), com back-merge para a `developer`.

## 2. Branches

| Branch | Origem | Destino | Merge | Para quê |
| :-- | :-- | :-- | :-- | :-- |
| `main` | — | — | **Merge commit** | O que está "em produção" na máquina. Só recebe a promoção ou uma `hotfix/*`. Cada merge pode gerar uma tag. |
| `developer` | `main` | `main` (via promoção) | **Squash** | Integração. Todo PR comum entra aqui e é testado com `up` antes de promover. |
| `feat/*`, `fix/*`, `refactor/*`, `chore/*`, `docs/*`, `ci/*` | `developer` | `developer` (ou `epic/*`) | Squash | Uma branch por task: `feat/12-variante-nava`. |
| `epic/<nome>` | `developer` | `developer` | Squash | Iniciativa de vários PRs interdependentes. |
| `hotfix/<nome>` | `main` | `main` | **Merge commit** | Correção urgente. |

A `developer` é só Squash porque cada PR vira **um** commit com o título do PR, e é esse histórico linear
que alimenta o resumo da promoção e o cálculo da versão. A `main` é só Merge commit porque o histórico da
`developer` chega inteiro, e o `promote` e o `release` comparam `main...developer`.

## 3. Branches de épico (`epic/*`)

**Quando usar:** vários PRs interdependentes que não devem entrar pela metade na `developer`. Por exemplo,
o Nava (variante, barra, dock, Control Center, Command Bar, atalhos novos).

**Quando não usar:** uma correção ou feature pequena que precisa sair antes. Ela vai direto para a
`developer`. Nunca segure uma correção por causa de um épico; se o épico precisar dela, sincronize.

**Ciclo de vida:**

1. Criar a partir da `developer` atualizada:
   ```bash
   git fetch origin && git checkout -b epic/nava origin/developer
   git push -u origin epic/nava
   ```
2. **Sub-PRs:** cada task sai da `epic/<nome>` e abre o PR **apontando para o épico**, em Squash:
   ```bash
   gh pr create --base epic/nava --title "feat(variants): #12 variante nava" --body "Closes #12"
   ```
   O `Closes #N` no sub-PR **não fecha** a issue (o merge não acontece na branch padrão); ele só documenta.
3. **Sincronizar** com a `developer` sempre que ela receber algo de que o épico depende, e antes do PR
   final (`git merge origin/developer` na `epic/*`).
4. **PR final** `epic/<nome>` → `developer`, em Squash, com título em Conventional Commits
   (`feat!: #10 nava`). **O corpo precisa listar todos os `Closes #N` e todos os sub-PRs**, porque o
   squash vira um único commit e o `promote`/`release` só enxergam o que está no commit e no corpo dos PRs:
   ```markdown
   ## Issues vinculadas
   Closes #11
   Closes #12

   ## Sub-PRs
   Sub-PR #20
   Sub-PR #21
   ```
5. A `epic/<nome>` é apagada depois do merge (a opção "apagar a branch ao mergear" cuida da remota).

## 4. Conventional Commits e títulos de PR

### Formato

```
tipo(escopo opcional)!: #N descrição curta no imperativo
```

- `tipo` em minúsculas; `escopo` opcional (`a-z`, `0-9`, `.`, `_`, `/`, `-`); `!` marca **breaking
  change**; depois vem `: ` (dois-pontos e espaço) e uma descrição com pelo menos 3 caracteres.
- Em português. `#N` é o número da issue, logo depois dos dois-pontos, quando houver uma.
- Válidos: `feat(variants): #12 variante nava`, `fix(caelestia): blur some depois do reload`,
  `feat(hypr)!: #15 layout scrolling por padrão`, `chore(flake): atualiza nixpkgs`.
- Inválidos: `caelestia: algo` (sem tipo), `update: algo` (tipo inexistente), `Feat: x` (maiúscula).

A mesma regex vale no hook local e no check `PR Title`:

```
^(feat|fix|perf|refactor|docs|style|test|build|ci|chore|revert)(\([a-z0-9._/-]+\))?!?: .{3,}$
```

Para ativar o hook, uma vez em cada clone: `git config core.hooksPath .githooks`.

### Tipos e impacto na versão

| Tipo | Quando usar | Versão |
| :-- | :-- | :-- |
| `feat` | funcionalidade ou visual novo (variante, atalho, componente do shell) | minor |
| `fix` | corrige algo quebrado | patch |
| `perf` | mais rápido ou mais leve sem mudar o comportamento | patch |
| `refactor` | reorganiza sem mudar o resultado | patch |
| `revert` | desfaz um commit anterior | patch |
| `docs` | README, CONTRIBUTING, comentários | sem tag |
| `style` | formatação (stylua, nixfmt) | sem tag |
| `test` | testes | sem tag |
| `build` | build e empacotamento | sem tag |
| `ci` | workflows do GitHub Actions | sem tag |
| `chore` | manutenção (`flake.lock`, limpeza) | sem tag |

Quando a promoção reúne vários commits, vale o **maior** impacto.

### Escopos

| Escopo | O quê |
| :-- | :-- |
| `variants` | variantes de UI (`files/hypr/variants/`, `variants` no `caelestia.nix`, `ui-variant`) |
| `caelestia` | shell Caelestia: QML, `topbar.patch`, settings |
| `hypr` | config Lua do Hyprland (`files/hypr/`) |
| `nixos` | sistema: `hosts/`, `modules/system/` |
| `home` | home-manager: `home/gab/`, quando não cabe num escopo mais específico |
| `flake` | `flake.nix`, `flake.lock` |
| `fish`, `kitty`, `nvim`, `tmux`, `zed`, `vscode`, `btop`, `fastfetch` | o app correspondente |
| `sddm` | login (qylock) |
| `opencode` | config e skills de agentes |

### Breaking changes

Marque com `!` depois do tipo/escopo (`feat(hypr)!: ...`) ou com `BREAKING CHANGE: <o que quebra>` numa
linha própria no corpo. Aqui, **breaking** é o que muda o uso do sistema e exige reaprender ou agir depois
do `up`: atalho trocado, app padrão trocado, layout de janelas diferente, variante removida. A partir da
`v1.0.0` (já estamos na 2.x), isso sobe a **major**.

## 5. Hotfix

1. Nasce da `main`: `git fetch origin && git checkout -b hotfix/blur-sumiu origin/main`
2. PR direto para a `main` (o check `Origem` libera `hotfix/*`), com `Closes #N` no corpo e **Merge commit**.
3. O `release.yml` gera a tag patch, o Release e fecha as issues.
4. **Back-merge obrigatório:** PR `main` → `developer` com o título `chore: back-merge da main na developer`
   (entra em Squash).

## 6. Configuração do GitHub

| Item | `developer` | `main` |
| :-- | :-- | :-- |
| Merge permitido (ruleset) | **Só Squash** | **Só Merge commit** |
| Mensagem do squash | título do PR | — |
| Checks | `PR Title` | `PR Title`, `Origem` |
| Quem mergeia | eu (o agente não mergeia sem eu pedir) | eu, manualmente |

Também: rebase desligado, "apagar a branch ao mergear" ligado e as labels `release:major`,
`release:minor`, `release:patch` e `release:skip` criadas.

## 7. Promoção e releases

### Promoção (`promote.yml`)

A cada push na `developer`, ele compara `main...developer` e abre ou atualiza o PR
**`chore: promove developer para main`**. O PR traz:

- o resumo por categoria (Features, Correções, Refatorações e Performance, Manutenção e Documentação),
- a **prévia da próxima versão**, e
- as issues que fecham ao mergear (os `Closes #N` de todos os PRs envolvidos, inclusive sub-PRs de épicos).

Ele não faz auto-merge. Antes de promover, rodo `up` a partir da `developer` e confiro.

### Versão (`release.yml`)

A cada push na `main`:

| Ordem | Condição | Resultado |
| :-- | :-- | :-- |
| 1 | label **`release:skip`** no PR | sem tag |
| 2 | label **`release:major`**, **`release:minor`** ou **`release:patch`** | força esse bump |
| 3 | breaking change (`!:` ou `BREAKING CHANGE:`) | **major** |
| 4 | algum `feat` | **minor** |
| 5 | algum `fix`, `perf`, `refactor` ou `revert` | **patch** |
| 6 | só `chore`, `docs`, `ci`, `test`, `style`, `build` | sem tag |

Ele cria a tag anotada `vX.Y.Z`, publica o GitHub Release (notas geradas pelo GitHub) e **fecha as
issues** citadas com `Closes #N` (escreva em inglês, uma por linha). É idempotente: se a tag já existe,
não faz nada.

**Base inicial:** enquanto não existir nenhuma tag `vX.Y.Z`, a base é **`v2.0.0`** (as tags `v1` e `v2`
antigas não são SemVer e são ignoradas). Daí em diante a base é a última tag: um `feat` sobe a minor e um breaking change sobe a major.

## 8. Antes de abrir o PR

- [ ] Branch a partir da `developer` (ou da `epic/*`, num sub-PR; ou da `main`, num hotfix)
- [ ] Título do PR em Conventional Commits (`tipo(escopo): #N descrição`)
- [ ] `Closes #N` no corpo, em inglês, uma issue por linha (em PR de épico, também `Sub-PR #N`)
- [ ] `sudo nixos-rebuild build --flake ~/dotfiles/nixos-config#nixos` passa
      (o shellcheck dos scripts `writeShellApplication` roda aqui)
- [ ] Se mexeu em variantes: testou `ui-variant <nome>` e `ui-variant toggle`
- [ ] Se mexeu em Lua: `stylua` (config em `stylua.toml`)
- [ ] README atualizado se mudou algum comando, atalho ou fluxo
