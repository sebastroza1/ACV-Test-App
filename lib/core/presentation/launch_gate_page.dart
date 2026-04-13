import 'package:flutter/material.dart';

import '../../features/user_profile/presentation/pages/profile_form_page.dart';
import '../di/injection_container.dart';
import 'home_screen.dart';
import '../../features/user_profile/presentation/cubit/user_profile_cubit.dart';

class LaunchGatePage extends StatefulWidget {
  const LaunchGatePage({super.key});

  static const String routeName = '/launch-gate';

  @override
  State<LaunchGatePage> createState() => _LaunchGatePageState();
}

class _LaunchGatePageState extends State<LaunchGatePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveNavigation());
  }

  Future<void> _resolveNavigation() async {
    final UserProfileCubit cubit = getIt<UserProfileCubit>();
    final bool hasProfile = await cubit.hasProfile();
    if (!mounted) {
      return;
    }

    if (hasProfile) {
      Navigator.of(context).pushReplacementNamed(HomeScreen.routeName);
      return;
    }

    Navigator.of(context).pushReplacementNamed(
      ProfileFormPage.routeName,
      arguments: const ProfileFormPageArgs(isMandatory: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
