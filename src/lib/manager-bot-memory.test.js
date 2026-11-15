import { test, expect } from "bun:test";
import { conversationMessages, draftMatchesConversation } from "./manager-bot-memory";

test("follow-up retains the payment and supplier from the preceding messages", () => {
  const messages = conversationMessages([
    { role: "user", content: "سجل دفعة لحديد حماة" },
    { role: "assistant", content: "كم قيمة الدفعة؟" },
  ], "خمسة ملايين كاش");
  expect(messages).toEqual([
    { role: "user", content: "سجل دفعة لحديد حماة" },
    { role: "assistant", content: "كم قيمة الدفعة؟" },
    { role: "user", content: "خمسة ملايين كاش" },
  ]);
});

test("new conversation does not inherit a previous party", () => {
  expect(conversationMessages([], "خمسة ملايين")).toEqual([{ role: "user", content: "خمسة ملايين" }]);
});

test("old confirmation cannot post after account, warehouse or conversation changes", () => {
  const s = { actor_id: "a", warehouse_id: "w", conversation_id: "c", chat_id: 10 };
  expect(draftMatchesConversation({ ...s }, s)).toBe(true);
  for (const key of ["actor_id", "warehouse_id", "conversation_id", "chat_id"]) {
    expect(draftMatchesConversation({ ...s, [key]: "other" }, s)).toBe(false);
  }
  expect(draftMatchesConversation({ chat_id: 10 }, s)).toBe(false);
});