import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/di/injection_container.dart';
import 'core/i18n/app_localizations.dart';
import 'core/presentation/home_screen.dart';
import 'features/arm_test/presentation/bloc/arm_test_bloc.dart';
import 'features/arm_test/presentation/pages/arm_test_page.dart';
import 'features/face_test/presentation/bloc/face_test_bloc.dart';
import 'features/face_test/presentation/pages/face_desktop_validator_page.dart';
import 'features/face_test/presentation/pages/face_test_page.dart';
import 'features/result_test/presentation/bloc/result_test_bloc.dart';
import 'features/result_test/presentation/pages/result_page.dart';
import 'features/speech_test/presentation/bloc/speech_test_bloc.dart';
import 'features/speech_test/presentation/pages/speech_test_page.dart';

class AcvTestApp extends StatelessWidget {
  const AcvTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (BuildContext context) => AppLocalizations.of(context).t('app_title'),
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      initialRoute: HomeScreen.routeName,
      onGenerateRoute: (RouteSettings settings) {
        switch (settings.name) {
          case HomeScreen.routeName:
            return MaterialPageRoute<void>(builder: (_) => const HomeScreen());
          case SpeechTestPage.routeName:
            final SpeechRoutePayload payload =
                (settings.arguments as SpeechRoutePayload?) ?? const SpeechRoutePayload();
            return MaterialPageRoute<void>(
              builder: (_) => BlocProvider<SpeechTestBloc>(
                create: (_) => getIt<SpeechTestBloc>(),
                child: SpeechTestPage(payload: payload),
              ),
            );
          case FaceTestPage.routeName:
            return MaterialPageRoute<void>(
              builder: (_) => BlocProvider<FaceTestBloc>(
                create: (_) => getIt<FaceTestBloc>(),
                child: const FaceTestPage(),
              ),
            );
          case FaceDesktopValidatorPage.routeName:
            return MaterialPageRoute<void>(builder: (_) => const FaceDesktopValidatorPage());
          case ArmTestPage.routeName:
            final ArmRoutePayload payload = settings.arguments! as ArmRoutePayload;
            return MaterialPageRoute<void>(
              builder: (_) => BlocProvider<ArmTestBloc>(
                create: (_) => getIt<ArmTestBloc>(),
                child: ArmTestPage(payload: payload),
              ),
            );
          case ResultPage.routeName:
            final ResultRoutePayload payload = settings.arguments! as ResultRoutePayload;
            return MaterialPageRoute<void>(
              builder: (_) => BlocProvider<ResultTestBloc>(
                create: (_) => getIt<ResultTestBloc>()..add(ResultStarted(payload)),
                child: ResultPage(payload: payload),
              ),
            );
          default:
            return MaterialPageRoute<void>(builder: (_) => const HomeScreen());
        }
      },
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.redAccent),
        useMaterial3: true,
      ),
    );
  }
}
