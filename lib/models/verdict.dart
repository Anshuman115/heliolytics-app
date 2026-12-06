import 'package:json_annotation/json_annotation.dart';

/// The server's training verdict for one day. The app reads it and never
/// computes it: Push, Train, Easy or Rest, absent until readiness is scored.
enum Verdict {
  @JsonValue('Push')
  push,
  @JsonValue('Train')
  train,
  @JsonValue('Easy')
  easy,
  @JsonValue('Rest')
  rest;

  String get label => switch (this) {
    push => 'Push',
    train => 'Train',
    easy => 'Easy',
    rest => 'Rest',
  };
}
