# Speak audio pipeline for FAST screening

This module is a preventive FAST Speech/Speak screening aid, not a medical diagnosis tool. It must not infer stroke by itself; it only contributes interpretable Speech observations to the broader FAST flow.

## Bifurcated audio analysis

### 1. `SpeechAudioAnalysisPath.raw`
The raw capture is the original input produced by the platform recorder/STT stack. Raw audio should not be denoised destructively before quality decisions.

### 2. `SpeechAudioAnalysisPath.analysisConservative`
The conservative analysis path is the source for operational/clinical metrics:

- onset latency
- voiced duration
- speech rate and approximate articulation rate
- pause count, long pause count, mean/max pause duration and pause ratio
- average level/dBFS
- adaptive noise floor
- clipping ratio
- quality gate flags

This path uses frame energy and adaptive noise-floor estimates. It intentionally avoids aggressive denoise, source separation, diarization, or normalization that could move temporal boundaries and bias pause/latency metrics.

### 3. `SpeechAudioAnalysisPath.operationalStt`
The operational STT path is allowed to use safe preparation for transcription (for example conservative normalization or future moderate noise reduction). Metrics used for FAST scoring must not be measured from this enhanced path.

`SpeechEnhancementAdapter` is a future extension point. The current app keeps `speech_to_text` as the active STT engine and does not add Whisper, Vosk, backend upload, source separation, diarization, WPE, MVDR, MetricGAN+, SepFormer, pyannote, NeMo or other heavy models.

## Conservative thresholds

These thresholds are operational MVP defaults and require calibration:

- Frames: 20 ms.
- Initial noise-floor calibration: first 400–500 ms where available.
- Speech frame: energy at least 6 dB above local noise floor for sustained frames.
- Merge gaps shorter than 150 ms to avoid over-fragmenting speech.
- Valid pause: silence >= 200 ms.
- Long pause: silence > 1000 ms.
- Useful voiced duration < 800 ms: `speech_too_short`.
- Clipping ratio > 1%: `speech_clipping_detected`.
- High noise floor with poor voice/noise separation: `speech_too_noisy`.
- Low average level/dBFS or poor separation from noise floor: `speech_low_volume`.

## Flags

- `speech_empty`: no valid voice/no attempts/no response.
- `speech_too_short`: useful voice duration below 800 ms.
- `speech_too_noisy`: noise floor is high or separation is poor.
- `speech_low_volume`: voice level is insufficient relative to the local floor.
- `speech_clipping_detected`: clip ratio exceeds 1%.
- `speech_unstable_capture`: missing or inconsistent capture data.
- `delayed_response_moderate`: onset latency between 2 and 5 seconds.
- `delayed_response_high`: onset latency above 5 seconds.
- `long_pause_detected`: at least one pause above 1000 ms.
- `fluency_observation` / `fluency_alert`: fluency/temporal score needs observation or alert.
- `words_accuracy_observation` / `words_accuracy_alert`: phrase word accuracy is outside green range.
- `similarity_observation` / `similarity_alert`: normalized Levenshtein similarity is outside green range.

## Quality gate behavior

If a critical audio-quality flag appears, Speech is `speak_risk_inconclusive` and the user must retry. Inconclusive Speech:

- does not calculate `fastRiskScore`,
- is not recorded in FAST visual history,
- does not advance to the global FAST result,
- is not treated as healthy or as stroke evidence.

## Jitter, shimmer and formants

Jitter, shimmer and formants are not central FAST score inputs in this mobile MVP. They are sensitive to noisy connected speech and denoise artifacts. If added later, they should be auxiliary only and preferably captured from a sustained /a/ vowel for 2–3 seconds. They do not diagnose stroke by themselves.

## Privacy

The app should not upload audio. By default it should store only aggregate metrics, flags, transcript if already captured by the current flow, the internal quality score, and FAST risk only for valid Speech results.

## Fluency calibration notes

A 200 ms threshold is used to segment candidate pauses, not to clinically penalize every short pause. Clear but naturally paced speech can be valid. The fluency score should weigh articulation rate and sustained/long pauses more than total speech rate, because short prompts make words-per-minute unstable.

`quality_failed` means the audio cannot be scored and the user should retry. `quality_degraded` means the audio has a warning (for example mild low volume or moderate noise) but can still be scored with caution. Fluency is not equivalent to speaking quickly; slow, clear speech with correct answers and no long pauses should not be treated as a severe Speech finding.
