import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/di/injection_container.dart';
import 'core/i18n/app_localizations.dart';
import 'core/locale/locale_cubit.dart';
import 'core/navigation/app_navigator.dart';
import 'core/presentation/home_screen.dart';
import 'core/presentation/launch_gate_page.dart';
import 'features/arm_test/presentation/bloc/arm_test_bloc.dart';
import 'features/cardiovascular/presentation/cubit/cardiovascular_cubit.dart';
import 'features/cardiovascular/domain/entities/cardio_models.dart';
import 'features/cardiovascular/presentation/pages/cardiovascular_pages.dart';
import 'features/arm_test/presentation/models/arm_route_payload.dart';
import 'features/arm_test/presentation/pages/arm_test_page.dart';
import 'features/face_test/presentation/bloc/face_test_bloc.dart';
import 'features/face_test/presentation/pages/face_test_page.dart';
import 'features/result_test/presentation/bloc/result_test_bloc.dart';
import 'features/result_test/presentation/pages/result_page.dart';
import 'features/speech_test/presentation/bloc/speech_test_bloc.dart';
import 'features/speech_test/presentation/pages/speech_test_page.dart';
import 'features/user_profile/presentation/cubit/user_profile_cubit.dart';
import 'features/user_profile/presentation/pages/profile_form_page.dart';
import 'screens/smartwatch_test_screen.dart';

class AcvTestApp extends StatelessWidget {
  const AcvTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LocaleCubit>.value(
      value: getIt<LocaleCubit>(),
      child: BlocBuilder<LocaleCubit, Locale>(
        builder: (BuildContext context, Locale locale) {
          return MaterialApp(
            navigatorKey: appNavigatorKey,
            locale: locale,
            onGenerateTitle: (BuildContext context) => AppLocalizations.of(context).t('app_title'),
            debugShowCheckedModeBanner: false,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            initialRoute: LaunchGatePage.routeName,
            onGenerateRoute: _buildRoute,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
              useMaterial3: true,
              scaffoldBackgroundColor: const Color(0xFFF7FAFE),
              cardTheme: const CardThemeData(color: Colors.white),
              appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: Color(0xFF12304A)),
            ),
          );
        },
      ),
    );
  }

  Route<void> _buildRoute(RouteSettings settings) {
    switch (settings.name) {
      case LaunchGatePage.routeName:
        return MaterialPageRoute<void>(builder: (_) => const LaunchGatePage());
      case HomeScreen.routeName:
        return MaterialPageRoute<void>(builder: (_) => const HomeScreen());
      case SmartwatchTestScreen.routeName:
        return MaterialPageRoute<void>(builder: (_) => const SmartwatchTestScreen());
      case ProfileFormPage.routeName:
        final ProfileFormPageArgs args =
            (settings.arguments as ProfileFormPageArgs?) ?? const ProfileFormPageArgs(isMandatory: false);
        return MaterialPageRoute<void>(
          builder: (_) => BlocProvider<UserProfileCubit>(
            create: (_) => getIt<UserProfileCubit>(),
            child: ProfileFormPage(args: args),
          ),
        );
      case SpeechTestPage.routeName:
        final SpeechRoutePayload payload = (settings.arguments as SpeechRoutePayload?) ?? const SpeechRoutePayload();
        return MaterialPageRoute<void>(
          builder: (_) => BlocProvider<SpeechTestBloc>(
            create: (_) => getIt<SpeechTestBloc>(),
            child: SpeechTestPage(payload: payload),
          ),
        );
      case FaceTestPage.routeName:
        final FaceRoutePayload payload = (settings.arguments as FaceRoutePayload?) ?? const FaceRoutePayload();
        return MaterialPageRoute<void>(
          builder: (_) => BlocProvider<FaceTestBloc>(
            create: (_) => getIt<FaceTestBloc>(),
            child: FaceTestPage(payload: payload),
          ),
        );
      case ArmTestPage.routeName:
        final ArmRoutePayload payload = (settings.arguments as ArmRoutePayload?) ?? const ArmRoutePayload();
        return MaterialPageRoute<void>(
          builder: (_) => BlocProvider<ArmTestBloc>(
            create: (_) => getIt<ArmTestBloc>(),
            child: ArmTestPage(payload: payload),
          ),
        );

      case CardiovascularHomePage.routeName:
        return MaterialPageRoute<void>(
          builder: (_) => BlocProvider<CardiovascularCubit>(
            create: (_) => getIt<CardiovascularCubit>(),
            child: const BloodPressureEntryPage(),
          ),
        );
      case BloodPressureEntryPage.routeName:
        final BloodPressureEntryPageArgs args =
            (settings.arguments as BloodPressureEntryPageArgs?) ?? const BloodPressureEntryPageArgs();
        return MaterialPageRoute<void>(
          builder: (_) => BlocProvider<CardiovascularCubit>(
            create: (_) => getIt<CardiovascularCubit>(),
            child: BloodPressureEntryPage(args: args),
          ),
        );
      case CardiovascularHistoryPage.routeName:
        return MaterialPageRoute<void>(
          builder: (_) => BlocProvider<CardiovascularCubit>(create: (_) => getIt<CardiovascularCubit>(), child: const CardiovascularHistoryPage()),
        );
      case CardiovascularSettingsPage.routeName:
        return MaterialPageRoute<void>(
          builder: (_) => BlocProvider<CardiovascularCubit>(create: (_) => getIt<CardiovascularCubit>(), child: const CardiovascularSettingsPage()),
        );
      case CardiovascularResultPage.routeName:
        final CardioMeasurement measurement = settings.arguments! as CardioMeasurement;
        return MaterialPageRoute<void>(
          builder: (_) => CardiovascularResultPage(measurement: measurement),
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
        return MaterialPageRoute<void>(builder: (_) => const LaunchGatePage());
    }
  }
}
