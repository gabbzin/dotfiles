# Ícones do card do sistema

| Arquivos | Origem | Licença |
|---|---|---|
| `antigravity-color`, `claudecode-color`, `codex-color`, `cursor`, `githubcopilot`, `opencode` | [lobe-icons](https://github.com/lobehub/lobe-icons) | MIT |
| todos os outros | [simple-icons](https://github.com/simple-icons/simple-icons) | CC0 1.0 |

As marcas e os logos são dos seus donos. Eles aparecem aqui só para identificar cada ferramenta.

Nos arquivos do lobe-icons, o tamanho `1em` virou `24`, porque o Qt não entende `em`.

## Adicionar um

1. Coloque o SVG nesta pasta. Nome terminado em `-color` mantém as cores; os outros são pintados com
   a cor do tema.
2. Inclua o item na lista `systemCard` do `home/gab/caelestia.nix`. Um `icon` sem `.svg` é procurado
   no tema de ícones do sistema (é o caso do T3 Code).
