import { describe, expect, test } from "bun:test";
import { parseBotToken, parseChatId, webhookUrl } from "./warehouse-bots.ts";
describe("warehouse bots", () => {
  test("accepts only BotFather-shaped tokens", () => {
    expect(parseBotToken("  123456789:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw ")).toBe("123456789:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw");
    expect(parseBotToken("123456789")).toBeNull();
    expect(parseBotToken("@masto_bot")).toBeNull();
  });
  test("chat ids may be negative groups and Arabic digits", () => {
    expect(parseChatId("-1001234567890")).toBe(-1001234567890);
    expect(parseChatId("٩٨٧٦٥٤٣٢١")).toBe(987654321);
    expect(parseChatId("abc")).toBeNull();
    expect(parseChatId("12.5")).toBeNull();
  });
  test("replies need an https address", () => {
    expect(webhookUrl("https://x.me/", "b1")).toBe("https://x.me/api/public/telegram/bot/b1");
    expect(webhookUrl("http://185.216.133.122", "b1")).toBeNull();
    expect(webhookUrl(null, "b1")).toBeNull();
  });
});
