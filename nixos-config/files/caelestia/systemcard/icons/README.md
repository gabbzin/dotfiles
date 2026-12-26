# Ícones do card do sistema

| Ícones | Origem | Licença |
|---|---|---|
| os desta pasta (agentes) | [lobe-icons](https://github.com/lobehub/lobe-icons) | MIT |
| todos os outros | [simple-icons](https://github.com/simple-icons/simple-icons), baixado no build (`systemCardIcons` no `home/gab/caelestia.nix`) | CC0 1.0 |

As marcas e os logos são dos seus donos. Eles aparecem aqui só para identificar cada ferramenta.

Um arquivo desta pasta ganha do simple-icons com o mesmo nome. Para incluir um, coloque o SVG aqui (com
`width` e `height` em número, porque o Qt não entende `em`) e faça o rebuild. Nome terminado em `-color`
mantém as cores; os outros são pintados com a cor do tema. Um `icon` sem `.svg` no `itens.json` é
procurado no tema de ícones do sistema (é o caso do T3 Code).
