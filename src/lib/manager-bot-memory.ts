export type ConversationMessage = { role: "user" | "assistant"; content: string };

/** Keep the most recent context bounded; never let historical messages authorize a posting. */
export function conversationMessages(history: ConversationMessage[], text: string): ConversationMessage[] {
  const recent = history.slice(-20).map((m) => ({ role: m.role, content: m.content.slice(0, 4000) }));
  return [...recent, { role: "user", content: text.slice(0, 2000) }];
}

export function draftMatchesConversation(draft: any, settings: any): boolean {
  return Boolean(settings.actor_id && settings.warehouse_id && settings.conversation_id &&
    draft.actor_id === settings.actor_id && draft.warehouse_id === settings.warehouse_id &&
    draft.conversation_id === settings.conversation_id && Number(draft.chat_id) === Number(settings.chat_id));
}