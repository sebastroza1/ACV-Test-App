import 'package:equatable/equatable.dart';

import 'speak_audio_metrics.dart';
import 'speak_result_model.dart';

class SpeakAudioQuality extends Equatable {
  const SpeakAudioQuality({
    required this.status,
    required this.flags,
    required this.metrics,
  });

  final SpeakQualityStatus status;
  final List<String> flags;
  final SpeakAudioMetrics metrics;

  bool get isValid => status != SpeakQualityStatus.failed;

  @override
  List<Object?> get props => <Object?>[status, flags, metrics];
}
