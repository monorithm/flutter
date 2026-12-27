/// The signal of a status. A color is never the only sign: the label tells the status in words.
enum MonoTone {
  /// No signal.
  neutral,

  /// Information.
  info,

  /// A good result.
  success,

  /// Something needs the attention of the user.
  warning,

  /// An error, or something that stopped.
  danger,

  /// A special item, for example new or promoted.
  highlight,
}
