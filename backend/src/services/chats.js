/**
 * Chat storage: one AIChat document per chat, messages embedded
 * (Data Dictionary, sheet "AIChat"). The TTL index on lastUsedAt deletes the
 * chat 15 days after its last use; create it in Atlas (Data Plan section 5).
 */

import crypto from 'node:crypto';

/** A messageId in the same shape as every other id in the project: 24 hex characters. */
export function newMessageId() {
  return crypto.randomBytes(12).toString('hex');
}

export function makeMessage(sender, text) {
  return { messageId: newMessageId(), sender, text, createdAt: new Date() };
}

/** The last N messages of a chat, for the model's context window. */
export function buildHistory(chat, maxMessages = 20) {
  const messages = chat?.messages ?? [];
  return messages.slice(-maxMessages).map((message) => ({ sender: message.sender, text: message.text }));
}
