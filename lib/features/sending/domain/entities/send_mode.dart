/// How WhatsApp was opened.
enum SendMode {
  /// Straight into the configured number's chat.
  directChat,

  /// WhatsApp's own contact picker (fallback); the user picks the chat.
  shareSheet,
}
