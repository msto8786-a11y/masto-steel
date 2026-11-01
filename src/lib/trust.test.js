import { describe, it, expect } from "vitest";
import { trustBalances } from "./trust";

const r = (o) => ({ kind: "import", weight: 0, material: "رول", material_spec: "3×150", party_name: "أحمد", stock_class: "standard", item_count: 0, ...o });

describe("trust balances", () => {
  it("subtracts exports and rolling consumption from the owner's coil", () => {
    const out = trustBalances([r({ weight: 1000 }), r({ kind: "export", weight: 400 })], "أحمد");
    expect(out[0].balance).toBe(600);
  });
  it("ignores other owners", () => {
    expect(trustBalances([r({ weight: 1000, party_name: "سامر" })], "أحمد")).toHaveLength(0);
  });
  it("drops fully exported items", () => {
    expect(trustBalances([r({ weight: 500 }), r({ kind: "export", weight: 500 })], "أحمد")).toHaveLength(0);
  });
});
