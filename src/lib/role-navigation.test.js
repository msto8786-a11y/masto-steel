import { describe, it, expect } from "bun:test";
import { canOpenRoleHome, resolveRole, roleHome, roleBackTo } from "./role-navigation";

describe("account-specific navigation", () => {
  it("returns manager movement details to manager, not keeper", () => {
    expect(roleBackTo("manager", "/dashboard")).toBe("/manager");
    expect(roleBackTo("manager", "/services")).toBe("/manager");
  });
  it("keeps accountant return navigation in the accountant interface", () => {
    expect(roleBackTo("accountant", "/dashboard")).toBe("/accountant");
    expect(roleBackTo("accountant", "/services")).toBe("/accountant");
  });
  it("keeps keeper and existing admin operational access", () => {
    expect(roleBackTo("keeper", "/services")).toBe("/services");
    expect(canOpenRoleHome("admin", "keeper")).toBe(true);
  });
  it("rejects another account's landing page", () => {
    for (const role of ["keeper", "manager", "accountant"]) {
      for (const page of ["keeper", "manager", "accountant", "admin"]) {
        expect(canOpenRoleHome(role, page)).toBe(role === page);
      }
    }
    expect(roleHome("manager")).toBe("/manager");
    expect(roleHome("keeper")).toBe("/dashboard");
    expect(roleHome("accountant")).toBe("/accountant");
    expect(roleHome("admin")).toBe("/admin");
  });
  it("does not misidentify missing or unknown roles as keeper", () => {
    expect(resolveRole([])).toBeNull();
    expect(resolveRole([{ role: "unknown" }])).toBeNull();
    expect(resolveRole([{ role: "keeper" }, { role: "manager" }])).toBe("manager");
    expect(roleBackTo(null, "/dashboard")).toBe("/");
  });
});