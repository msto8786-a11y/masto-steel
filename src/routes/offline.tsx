import { createFileRoute, redirect } from "@tanstack/react-router";

// Keep previously published URLs valid; local operations are retired.
export const Route = createFileRoute("/offline")({
  beforeLoad: () => { throw redirect({ to: "/", replace: true, statusCode: 301 }); },
});
