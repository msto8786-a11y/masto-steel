import { describe, expect, test } from "bun:test";
import { canReturn, remainingReturnable } from "./returns.ts";
describe("returns", () => {
  test("return weight cannot exceed exported weight minus earlier returns", () => {
    expect(remainingReturnable(1000, [300, 200])).toBe(500);
    expect(canReturn(1000, [300, 200], 500)).toBe(true);
    expect(canReturn(1000, [300, 200], 500.5)).toBe(false);
    expect(canReturn(1000, [], 0)).toBe(false);
    expect(remainingReturnable(100, [150])).toBe(0);
  });
});
