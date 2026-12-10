// Carrega o logic.js da Now Bar (biblioteca JS do QML, `.pragma library`) no Node para os testes.
// As funções do topo do arquivo viram propriedades do contexto do vm.
import { readFileSync } from "node:fs";
import vm from "node:vm";

export function loadLogic() {
  const src = readFileSync(new URL("../logic.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "");
  const ctx = {};
  vm.createContext(ctx);
  vm.runInContext(src, ctx, { filename: "logic.js" });
  return ctx;
}

// Arrays e objetos criados dentro do vm têm outro protótipo: o deepStrictEqual exige normalizar.
export const plain = x => JSON.parse(JSON.stringify(x));
