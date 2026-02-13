import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/i18n/app_localizations.dart';
import 'core/router/app_router.dart';
import 'features/profile_clinical/presentation/bloc/profile_clinical_bloc.dart';
import 'features/profile_clinical/presentation/pages/home_page.dart';
import 'features/settings/presentation/bloc/settings_bloc.dart';

/// App raíz: define tema, localización y navegación.
class AcvTestApp extends StatelessWidget {
  const AcvTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => SettingsBloc()..add(const LoadSettings())),
        BlocProvider(create: (_) => ProfileClinicalBloc()..add(const LoadProfileRequested())),
      ],
      child: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          final locale = Locale(state.languageCode);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            onGenerateRoute: AppRouter.generateRoute,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HomePage(),
          );
        },
      ),
    );
  }
}
