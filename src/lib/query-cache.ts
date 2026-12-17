import { QueryClient } from "@tanstack/react-query";

// Only catalog/setup reads may stay fresh between visits. Stock, prices,
// verification and access checks always revalidate when their screen opens.
const catalogKeys = ["materials", "material_specs", "material-id", "warehouses", "invoice-footer", "printers"];

export function createAppQueryClient() {
  const client = new QueryClient({
    defaultOptions: {
      queries: { staleTime: 0, gcTime: 10 * 60_000, refetchOnWindowFocus: true, refetchOnReconnect: true },
    },
  });
  for (const key of catalogKeys) {
    client.setQueryDefaults([key], { staleTime: 60_000, refetchOnWindowFocus: false });
  }
  return client;
}