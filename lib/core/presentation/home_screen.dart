import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/arm_test/presentation/models/arm_route_payload.dart';
import '../../features/arm_test/presentation/pages/arm_test_page.dart';
import '../../features/cardiovascular/presentation/pages/cardiovascular_pages.dart';
import '../../features/cardiovascular/data/services/cardio_notification_service.dart';
import '../../features/face_test/presentation/pages/face_test_page.dart';
import '../../features/speech_test/presentation/pages/speech_test_page.dart';
import '../../features/user_profile/domain/entities/user_profile.dart';
import '../../screens/smartwatch_test_screen.dart';
import '../../features/user_profile/domain/repositories/user_profile_repository.dart';
import '../../features/user_profile/presentation/pages/profile_form_page.dart';
import '../di/injection_container.dart';
import '../i18n/app_localizations.dart';
import '../locale/locale_cubit.dart';
import '../utils/fast_visual_preferences.dart';
import '../utils/permission_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  static const String routeName = '/';

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PermissionService _permissionService = PermissionService();
  late final FastVisualPreferences _visualPreferences;
  bool _consented = false;
  FastDailyVisualState _dailyState = const FastDailyVisualState();

  @override
  void initState() {
    super.initState();
    _visualPreferences = getIt<FastVisualPreferences>();
    _consented = _visualPreferences.hasConsent;
    _dailyState = _visualPreferences.loadDailyState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureProfileExists();
      _showNotificationMessageIfNeeded();
    });
  }

  void _showNotificationMessageIfNeeded() {
    final String? messageKey =
        getIt<CardioNotificationService>().takePendingMessageKey();
    if (messageKey == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).t(messageKey))),
    );
  }

  Future<void> _ensureProfileExists() async {
    final UserProfile? profile = await getIt<UserProfileRepository>().getProfile();
    if ((profile == null || !profile.isComplete) && mounted) {
      Navigator.of(context).pushReplacementNamed(ProfileFormPage.routeName,
          arguments: const ProfileFormPageArgs(isMandatory: true));
    }
  }

  Future<void> _setConsent(bool value) async {
    await _visualPreferences.setConsent(value);
    if (mounted) setState(() => _consented = value);
  }

  Future<void> _openModule(FastModule module) async {
    await _permissionService.requestFastPermissions();
    if (!mounted) return;
    switch (module) {
      case FastModule.face:
        await Navigator.of(context).pushNamed(FaceTestPage.routeName,
            arguments: const FaceRoutePayload(mode: FastFlowMode.standalone));
      case FastModule.arm:
        await Navigator.of(context).pushNamed(ArmTestPage.routeName,
            arguments: const ArmRoutePayload(mode: FastFlowMode.standalone));
      case FastModule.speech:
        await Navigator.of(context).pushNamed(SpeechTestPage.routeName,
            arguments: const SpeechRoutePayload(mode: FastFlowMode.standalone));
    }
    _refreshDailyState();
  }

  Future<void> _startFastFlow() async {
    await _permissionService.requestFastPermissions();
    if (!mounted) return;
    await Navigator.of(context).pushNamed(FaceTestPage.routeName,
        arguments: const FaceRoutePayload(mode: FastFlowMode.complete));
    _refreshDailyState();
  }

  void _refreshDailyState() {
    if (mounted) setState(() => _dailyState = _visualPreferences.loadDailyState());
  }

  Future<void> _showLanguageSelector(BuildContext context) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final LocaleCubit cubit = context.read<LocaleCubit>();
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          ListTile(title: Text(l10n.t('language_selector_title'))),
          for (final ({String tag, String label}) option in <({String tag, String label})>[
            (tag: LocaleCubit.spanishTag, label: l10n.t('language_spanish')),
            (tag: LocaleCubit.englishTag, label: l10n.t('language_english')),
          ])
            RadioListTile<String>(
              value: option.tag,
              groupValue: cubit.localeTag,
              title: Text(option.label),
              onChanged: (String? value) async {
                if (value != null) await cubit.setLocaleTag(value);
                if (sheetContext.mounted) Navigator.of(sheetContext).pop();
              },
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.t('home_title')),
        actions: <Widget>[
          IconButton(icon: const Icon(Icons.translate_rounded), tooltip: l10n.t('language_selector_title'), onPressed: () => _showLanguageSelector(context)),
          IconButton(icon: const Icon(Icons.account_circle_outlined), tooltip: l10n.t('profile_title'), onPressed: () => Navigator.of(context).pushNamed(ProfileFormPage.routeName, arguments: const ProfileFormPageArgs(isMandatory: false))),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
          Card(
            color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.45),
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Icon(Icons.health_and_safety_outlined, color: Theme.of(context).colorScheme.primary, size: 34),
                const SizedBox(height: 10),
                Text(l10n.t('home_fast_modules'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(l10n.t('home_disclaimer')),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 0,
            child: CheckboxListTile(
              value: _consented,
              title: Text(l10n.t('home_consent'), style: const TextStyle(fontWeight: FontWeight.w600)),
              activeColor: Theme.of(context).colorScheme.primary,
              onChanged: (bool? value) => _setConsent(value ?? false),
            ),
          ),
          if (!_consented) ...<Widget>[
            const SizedBox(height: 8),
            Text(l10n.t('home_consent_required'), style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
          ],
          const SizedBox(height: 20),
          _FastModuleCard(icon: Icons.face_outlined, title: l10n.t('home_face_module'), status: _dailyState.face, enabled: _consented, onTap: () => _openModule(FastModule.face)),
          const SizedBox(height: 12),
          _FastModuleCard(icon: Icons.front_hand_outlined, title: l10n.t('home_arm_module'), status: _dailyState.arm, enabled: _consented, onTap: () => _openModule(FastModule.arm)),
          const SizedBox(height: 12),
          _FastModuleCard(icon: Icons.record_voice_over_outlined, title: l10n.t('home_speech_module'), status: _dailyState.speech, enabled: _consented, onTap: () => _openModule(FastModule.speech)),
          const SizedBox(height: 20),
          FilledButton.icon(onPressed: _consented ? _startFastFlow : null, icon: const Icon(Icons.play_arrow_rounded), label: Text(l10n.t('home_start')), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54))),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pushNamed(SmartwatchTestScreen.routeName),
            icon: const Icon(Icons.watch_outlined),
            label: const Text('Test Smartwatch'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pushNamed(BloodPressureEntryPage.routeName),
            icon: const Icon(Icons.monitor_heart_outlined),
            label: Text(l10n.t('home_record_pressure_pulse')),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pushNamed(CardiovascularHistoryPage.routeName),
            icon: const Icon(Icons.history),
            label: Text(l10n.t('home_pressure_history')),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ]),
      ),
    );
  }
}

class _FastModuleCard extends StatelessWidget {
  const _FastModuleCard({required this.icon, required this.title, required this.status, required this.enabled, required this.onTap});
  final IconData icon;
  final String title;
  final FastVisualStatus status;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Color color = !enabled ? Colors.grey : switch (status) {
      FastVisualStatus.none => Theme.of(context).colorScheme.primary,
      FastVisualStatus.healthy => const Color(0xFF238636),
      FastVisualStatus.suspicion => const Color(0xFFE09F00),
      FastVisualStatus.highRisk => const Color(0xFFD32F2F),
    };
    final String statusLabel = switch (status) {
      FastVisualStatus.none => l10n.t('home_status_pending'),
      FastVisualStatus.healthy => l10n.t('home_status_healthy'),
      FastVisualStatus.suspicion => l10n.t('home_status_suspicion'),
      FastVisualStatus.highRisk => l10n.t('home_status_high'),
    };
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: status == FastVisualStatus.none || !enabled ? Colors.white : color.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: color.withValues(alpha: 0.55), width: 1.3)),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: <Widget>[
              Container(padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: color, size: 28)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)), const SizedBox(height: 3), Text(statusLabel, style: TextStyle(color: color, fontWeight: FontWeight.w600))])),
              Icon(Icons.chevron_right_rounded, color: color),
            ]),
          ),
        ),
      ),
    );
  }
}
