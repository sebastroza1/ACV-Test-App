import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../domain/entities/profile_clinical.dart';
import '../bloc/profile_clinical_bloc.dart';

/// Formulario resumido de onboarding. Puede extenderse con todos los checklists clínicos.
class ProfileOnboardingPage extends StatefulWidget {
  const ProfileOnboardingPage({super.key});

  @override
  State<ProfileOnboardingPage> createState() => _ProfileOnboardingPageState();
}

class _ProfileOnboardingPageState extends State<ProfileOnboardingPage> {
  final _name = TextEditingController();
  final _lastName = TextEditingController();
  final _age = TextEditingController();
  final _phone = TextEditingController();
  bool _consent = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('onboarding_title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _name),
          TextField(controller: _lastName),
          TextField(controller: _age, keyboardType: TextInputType.number),
          TextField(controller: _phone, keyboardType: TextInputType.phone),
          CheckboxListTile(
            value: _consent,
            title: Text(l10n.t('consent_question')),
            onChanged: (value) => setState(() => _consent = value ?? false),
          ),
          ElevatedButton(
            onPressed: () {
              final profile = ProfileClinical(
                name: _name.text,
                lastName: _lastName.text,
                age: int.tryParse(_age.text) ?? 0,
                phone: _phone.text,
                consentAccepted: _consent,
                medicalHistory: const [],
                faceConfounders: const [],
                armConfounders: const [],
                speechConfounders: const [],
                smoking: 'none',
                alcohol: 'never',
                physicalActivity: 'never',
                sleep: '<6',
                stress: 'high',
                takesMedication: false,
                medicationNotes: '',
              );
              context.read<ProfileClinicalBloc>().add(SaveProfileRequested(profile));
              Navigator.pop(context);
            },
            child: Text(l10n.t('save')),
          ),
        ],
      ),
    );
  }
}
