import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/router/app_router.dart';
import '../bloc/speech_test_bloc.dart';

class SpeechTestPage extends StatelessWidget {
  const SpeechTestPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocProvider(
      create: (_) => SpeechTestBloc(),
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.t('speech_page_title'))),
        body: BlocBuilder<SpeechTestBloc, SpeechTestState>(
          builder: (context, state) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('"Hoy me siento bien y puedo sonreír sin dificultad"'),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () => context.read<SpeechTestBloc>().add(const SpeechTestStarted()),
                    child: const Text('Grabar (mock)'),
                  ),
                  if (state.result != null) Text('WPM: ${state.result!.wordsPerMinute} - Score: ${state.result!.score}'),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () => Navigator.pushNamed(context, AppRouter.face),
                    child: Text(l10n.t('next')),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
