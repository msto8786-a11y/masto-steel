import { describe, expect, test } from "bun:test";
import { createAppQueryClient } from "./query-cache.ts";

describe("safe navigation cache", () => {
  test("reuses catalog reads for one minute and refreshes after a saved change", async () => {
    const client = createAppQueryClient();
    let reads = 0;
    const options = { queryKey: ["materials", "names"], queryFn: async () => ++reads };
    try {
      expect(await client.fetchQuery(options)).toBe(1);
      expect(await client.fetchQuery(options)).toBe(1);
      await client.invalidateQueries({ queryKey: ["materials"] });
      expect(await client.fetchQuery(options)).toBe(2);
      expect(client.getQueryDefaults(["materials"]).staleTime).toBe(60_000);
      client.setQueryData(options.queryKey, 2, { updatedAt: Date.now() - 61_000 });
      expect(await client.fetchQuery(options)).toBe(3);
    } finally { client.clear(); }
  });

  test("stock and access reads revalidate instead of trusting fresh cached balances", async () => {
    const client = createAppQueryClient();
    try {
      for (const key of ["inventory", "export-stock", "current-staff", "invoice-detail-prices"]) {
        let reads = 0;
        const options = { queryKey: [key], queryFn: async () => ++reads };
        expect(await client.fetchQuery(options)).toBe(1);
        expect(await client.fetchQuery(options)).toBe(2);
      }
    } finally { client.clear(); }
  });

  test("separate clients do not share user or warehouse data", () => {
    const first = createAppQueryClient();
    const second = createAppQueryClient();
    try {
      first.setQueryData(["inventory"], [{ warehouse: "A" }]);
      expect(second.getQueryData(["inventory"])).toBeUndefined();
      first.clear();
      expect(first.getQueryData(["inventory"])).toBeUndefined();
      expect(first.getDefaultOptions().queries.gcTime).toBe(600_000);
    } finally { first.clear(); second.clear(); }
  });
});