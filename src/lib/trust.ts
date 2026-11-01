export type TrustRow = {
  kind: "import" | "export";
  weight: number;
  material: string;
  material_spec: string | null;
  party_name: string | null;
  stock_class: string;
  item_count: number | null;
};

export type TrustBalance = { material: string; spec: string; cls: string; inW: number; outW: number; balance: number };

/** Remaining weight held for one trust owner, grouped by material/spec/class. Rows with zero balance are dropped. */
export function trustBalances(rows: TrustRow[], party: string): TrustBalance[] {
  const map = new Map<string, TrustBalance>();
  for (const r of rows) {
    if ((r.party_name ?? "").trim() !== party.trim()) continue;
    if (r.stock_class === "scrap") continue;
    const spec = (r.material_spec ?? "").trim();
    const key = [r.material.trim(), spec, r.stock_class].join("|");
    const g = map.get(key) ?? { material: r.material.trim(), spec, cls: r.stock_class, inW: 0, outW: 0, balance: 0 };
    const w = Number(r.weight) || 0;
    if (r.kind === "import") g.inW += w;
    else g.outW += w;
    g.balance = Math.round((g.inW - g.outW) * 1000) / 1000;
    map.set(key, g);
  }
  return [...map.values()].filter((g) => Math.abs(g.balance) > 0.0005);
}

export function trustClassLabel(cls: string) {
  return cls === "trust_rolled" ? "ألواح مدرفلة" : cls === "sheets" ? "ألواح" : "رول / مادة";
}
