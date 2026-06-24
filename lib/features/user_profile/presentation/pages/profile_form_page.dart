import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../domain/entities/profile_risk_assessment.dart';
import '../../domain/entities/user_profile.dart';
import '../cubit/user_profile_cubit.dart';
import '../cubit/user_profile_state.dart';

class ProfileFormPageArgs {
  const ProfileFormPageArgs({required this.isMandatory});

  final bool isMandatory;
}

class ProfileFormPage extends StatefulWidget {
  const ProfileFormPage({required this.args, super.key});

  static const String routeName = '/profile';

  final ProfileFormPageArgs args;

  @override
  State<ProfileFormPage> createState() => _ProfileFormPageState();
}

class _ProfileFormPageState extends State<ProfileFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _runController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _sleepHoursController = TextEditingController();
  final TextEditingController _medicationController = TextEditingController();
  final TextEditingController _allergiesController = TextEditingController();
  final TextEditingController _observationsController = TextEditingController();
  final List<_EmergencyContactControllers> _emergencyContacts = <_EmergencyContactControllers>[
    _EmergencyContactControllers(),
  ];

  DateTime? _birthDate;
  BiologicalSex? _sex;
  bool? _isSmoker;
  bool? _drinksAlcohol;
  PhysicalActivityLevel? _physicalActivity;
  DietQuality? _dietQuality;
  bool? _hasHypertension;
  bool? _hasDiabetes;
  bool? _hasPreviousStroke;
  bool? _hasHeartDisease;
  bool? _hasHighCholesterol;

  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    context.read<UserProfileCubit>().loadProfile();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _runController.dispose();
    _phoneController.dispose();
    _sleepHoursController.dispose();
    _medicationController.dispose();
    _allergiesController.dispose();
    _observationsController.dispose();
    for (final _EmergencyContactControllers contact in _emergencyContacts) {
      contact.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !widget.args.isMandatory,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.args.isMandatory,
          title: Text(l10n.t('profile_title')),
        ),
        body: BlocConsumer<UserProfileCubit, UserProfileState>(
          listener: (BuildContext context, UserProfileState state) {
            if (state.status == UserProfileStatus.saved) {
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(SnackBar(content: Text(l10n.t('profile_save_success'))));

              if (widget.args.isMandatory) {
                Navigator.of(context).pushNamedAndRemoveUntil('/launch-gate', (Route<dynamic> route) => false);
              } else {
                Navigator.of(context).pop();
              }
            }

            if (state.status == UserProfileStatus.error && state.errorMessage != null) {
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(SnackBar(content: Text(l10n.t(state.errorMessage!))));
            }
          },
          builder: (BuildContext context, UserProfileState state) {
            if (state.status == UserProfileStatus.loading && !_initialized) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!_initialized) {
              _loadForm(state.profile);
              _initialized = true;
            }

            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  if (state.profile != null && state.assessment != null)
                    _SummaryCard(profile: state.profile!, assessment: state.assessment!),
                  _sectionTitle(l10n.t('profile_section_personal')),
                  TextFormField(
                    controller: _firstNameController,
                    decoration: InputDecoration(labelText: l10n.t('profile_first_name')),
                    validator: (String? value) {
                      if (value == null || value.trim().isEmpty) {
                        return l10n.t('profile_error_required_first_name');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _lastNameController,
                    decoration: InputDecoration(labelText: l10n.t('profile_last_name')),
                    validator: (String? value) {
                      if (value == null || value.trim().isEmpty) {
                        return l10n.t('profile_error_required_last_name');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _pickBirthDate,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      _birthDate == null
                          ? l10n.t('profile_birth_date')
                          : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
                    ),
                  ),
                  if (_birthDate != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '${l10n.t('profile_age')}: ${_calculateAge(_birthDate!)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<BiologicalSex>(
                    value: _sex,
                    decoration: InputDecoration(labelText: l10n.t('profile_sex')),
                    items: BiologicalSex.values
                        .map(
                          (BiologicalSex sex) => DropdownMenuItem<BiologicalSex>(
                            value: sex,
                            child: Text(l10n.t('profile_sex_${sex.name}')),
                          ),
                        )
                        .toList(),
                    onChanged: (BiologicalSex? value) => setState(() => _sex = value),
                    validator: (BiologicalSex? value) =>
                        value == null ? l10n.t('profile_error_required_sex') : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _runController,
                    decoration: InputDecoration(labelText: l10n.t('profile_run_optional')),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: l10n.t('profile_phone_optional')),
                  ),
                  const SizedBox(height: 24),
                  _sectionTitle(l10n.t('profile_section_emergency_contact')),
                  Text(l10n.t('profile_emergency_contact_help')),
                  const SizedBox(height: 12),
                  ...List<Widget>.generate(_emergencyContacts.length, (int index) {
                    final _EmergencyContactControllers contact = _emergencyContacts[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    l10n.t(
                                      'profile_emergency_contact_number',
                                      <String, Object?>{'number': index + 1},
                                    ),
                                  ),
                                ),
                                if (_emergencyContacts.length > 1)
                                  IconButton(
                                    tooltip: l10n.t('profile_remove_emergency_contact'),
                                    onPressed: () => _removeEmergencyContact(index),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                              ],
                            ),
                            TextFormField(
                              controller: contact.name,
                              decoration: InputDecoration(labelText: l10n.t('profile_emergency_contact_name')),
                              validator: (String? value) => value == null || value.trim().isEmpty
                                  ? l10n.t('profile_error_required_emergency_contact_name')
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: contact.phone,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(labelText: l10n.t('profile_emergency_contact_phone')),
                              validator: (String? value) => UserProfile.isValidPhone(value)
                                  ? null
                                  : l10n.t('profile_error_required_emergency_contact_phone'),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: contact.relationship,
                              decoration: InputDecoration(
                                labelText: l10n.t('profile_emergency_contact_relationship_optional'),
                                helperText: l10n.t('profile_emergency_contact_relationship_helper'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _addEmergencyContact,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: Text(l10n.t('profile_add_emergency_contact')),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _sectionTitle(l10n.t('profile_section_habits')),
                  _boolDropdown(
                    context: context,
                    label: l10n.t('profile_smoker'),
                    value: _isSmoker,
                    onChanged: (bool? value) => setState(() => _isSmoker = value),
                  ),
                  const SizedBox(height: 12),
                  _boolDropdown(
                    context: context,
                    label: l10n.t('profile_alcohol'),
                    value: _drinksAlcohol,
                    onChanged: (bool? value) => setState(() => _drinksAlcohol = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<PhysicalActivityLevel>(
                    value: _physicalActivity,
                    decoration: InputDecoration(labelText: l10n.t('profile_physical_activity')),
                    items: PhysicalActivityLevel.values
                        .map(
                          (PhysicalActivityLevel level) => DropdownMenuItem<PhysicalActivityLevel>(
                            value: level,
                            child: Text(l10n.t('profile_activity_${level.name}')),
                          ),
                        )
                        .toList(),
                    onChanged: (PhysicalActivityLevel? value) =>
                        setState(() => _physicalActivity = value),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _sleepHoursController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: l10n.t('profile_sleep_hours')),
                    validator: (String? value) {
                      if (value == null || value.trim().isEmpty) {
                        return null;
                      }
                      final double? parsed = double.tryParse(value);
                      if (parsed == null || parsed < 0 || parsed > 24) {
                        return l10n.t('profile_error_sleep_hours_invalid');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<DietQuality>(
                    value: _dietQuality,
                    decoration: InputDecoration(labelText: l10n.t('profile_diet')),
                    items: DietQuality.values
                        .map(
                          (DietQuality diet) => DropdownMenuItem<DietQuality>(
                            value: diet,
                            child: Text(l10n.t('profile_diet_${diet.name}')),
                          ),
                        )
                        .toList(),
                    onChanged: (DietQuality? value) => setState(() => _dietQuality = value),
                  ),
                  const SizedBox(height: 24),
                  _sectionTitle(l10n.t('profile_section_clinical_history')),
                  _boolDropdown(
                    context: context,
                    label: l10n.t('profile_hypertension'),
                    value: _hasHypertension,
                    onChanged: (bool? value) => setState(() => _hasHypertension = value),
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  _boolDropdown(
                    context: context,
                    label: l10n.t('profile_diabetes'),
                    value: _hasDiabetes,
                    onChanged: (bool? value) => setState(() => _hasDiabetes = value),
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  _boolDropdown(
                    context: context,
                    label: l10n.t('profile_previous_stroke'),
                    value: _hasPreviousStroke,
                    onChanged: (bool? value) => setState(() => _hasPreviousStroke = value),
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  _boolDropdown(
                    context: context,
                    label: l10n.t('profile_heart_disease'),
                    value: _hasHeartDisease,
                    onChanged: (bool? value) => setState(() => _hasHeartDisease = value),
                  ),
                  const SizedBox(height: 12),
                  _boolDropdown(
                    context: context,
                    label: l10n.t('profile_high_cholesterol'),
                    value: _hasHighCholesterol,
                    onChanged: (bool? value) => setState(() => _hasHighCholesterol = value),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _medicationController,
                    decoration: InputDecoration(labelText: l10n.t('profile_relevant_medication')),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _allergiesController,
                    decoration: InputDecoration(labelText: l10n.t('profile_relevant_allergies')),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _observationsController,
                    decoration: InputDecoration(labelText: l10n.t('profile_clinical_observations')),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  if (state.assessment != null)
                    OutlinedButton.icon(
                      onPressed: () => _showRecommendations(
                        recommendations: state.recommendations,
                        assessment: state.assessment!,
                      ),
                      icon: const Icon(Icons.tips_and_updates_outlined),
                      label: Text(l10n.t('profile_recommendations_button')),
                    ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: state.status == UserProfileStatus.saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(l10n.t('profile_save')),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
    );
  }

  Widget _boolDropdown({
    required BuildContext context,
    required String label,
    required bool? value,
    required ValueChanged<bool?> onChanged,
    bool isRequired = false,
  }) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return DropdownButtonFormField<bool>(
      value: value,
      decoration: InputDecoration(labelText: label),
      items: <DropdownMenuItem<bool>>[
        DropdownMenuItem<bool>(value: true, child: Text(l10n.t('profile_yes'))),
        DropdownMenuItem<bool>(value: false, child: Text(l10n.t('profile_no'))),
      ],
      onChanged: onChanged,
      validator: (bool? fieldValue) {
        if (isRequired && fieldValue == null) {
          return l10n.t('profile_error_required_yes_no');
        }
        return null;
      },
    );
  }

  Future<void> _pickBirthDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 120),
      lastDate: now,
      initialDate: _birthDate ?? DateTime(now.year - 30),
    );

    if (picked != null) {
      setState(() {
        _birthDate = picked;
      });
    }
  }

  int _calculateAge(DateTime birthDate) {
    final DateTime now = DateTime.now();
    int age = now.year - birthDate.year;
    final bool birthdayPending =
        now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day);
    if (birthdayPending) {
      age--;
    }
    return age;
  }

  void _loadForm(UserProfile? profile) {
    if (profile == null) {
      return;
    }

    _firstNameController.text = profile.firstName;
    _lastNameController.text = profile.lastName;
    _runController.text = profile.runIdentifier ?? '';
    _phoneController.text = profile.phoneNumber ?? '';
    _sleepHoursController.text = profile.sleepHours?.toString() ?? '';
    _medicationController.text = profile.relevantMedication ?? '';
    _allergiesController.text = profile.relevantAllergies ?? '';
    _observationsController.text = profile.clinicalObservations ?? '';
    if (profile.emergencyContacts.isNotEmpty) {
      for (final _EmergencyContactControllers contact in _emergencyContacts) {
        contact.dispose();
      }
      _emergencyContacts
        ..clear()
        ..addAll(profile.emergencyContacts.map(_EmergencyContactControllers.fromContact));
    }

    _birthDate = profile.birthDate;
    _sex = profile.sex;
    _isSmoker = profile.isSmoker;
    _drinksAlcohol = profile.drinksAlcohol;
    _physicalActivity = profile.physicalActivityLevel;
    _dietQuality = profile.dietQuality;
    _hasHypertension = profile.hasHypertension;
    _hasDiabetes = profile.hasDiabetes;
    _hasPreviousStroke = profile.hasPreviousStroke;
    _hasHeartDisease = profile.hasHeartDisease;
    _hasHighCholesterol = profile.hasHighCholesterol;
  }

  UserProfile _buildProfile() {
    final DateTime birthDate = _birthDate!;
    return UserProfile(
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      age: _calculateAge(birthDate),
      sex: _sex ?? BiologicalSex.other,
      birthDate: birthDate,
      runIdentifier: _runController.text.trim().isEmpty ? null : _runController.text.trim(),
      phoneNumber: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      isSmoker: _isSmoker ?? false,
      drinksAlcohol: _drinksAlcohol ?? false,
      physicalActivityLevel: _physicalActivity ?? PhysicalActivityLevel.medium,
      sleepHours: double.tryParse(_sleepHoursController.text.trim()),
      dietQuality: _dietQuality ?? DietQuality.intermediate,
      hasHypertension: _hasHypertension ?? false,
      hasDiabetes: _hasDiabetes ?? false,
      hasPreviousStroke: _hasPreviousStroke ?? false,
      hasHeartDisease: _hasHeartDisease ?? false,
      hasHighCholesterol: _hasHighCholesterol ?? false,
      relevantMedication: _medicationController.text.trim().isEmpty ? null : _medicationController.text.trim(),
      relevantAllergies: _allergiesController.text.trim().isEmpty ? null : _allergiesController.text.trim(),
      clinicalObservations:
          _observationsController.text.trim().isEmpty ? null : _observationsController.text.trim(),
      emergencyContacts: _emergencyContacts
          .map(
            (_EmergencyContactControllers contact) => EmergencyContact(
              name: contact.name.text.trim(),
              phoneNumber: contact.phone.text.trim(),
              relationship: contact.relationship.text.trim().isEmpty
                  ? null
                  : contact.relationship.text.trim(),
            ),
          )
          .toList(),
    );
  }

  void _addEmergencyContact() {
    setState(() => _emergencyContacts.add(_EmergencyContactControllers()));
  }

  void _removeEmergencyContact(int index) {
    if (_emergencyContacts.length == 1) return;
    setState(() {
      _emergencyContacts.removeAt(index).dispose();
    });
  }

  void _save() {
    final bool valid = _formKey.currentState?.validate() ?? false;
    if (!valid) {
      return;
    }

    if (_birthDate == null) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).t('profile_error_birth_date_required'))));
      return;
    }

    if (_hasHypertension == null || _hasDiabetes == null || _hasPreviousStroke == null) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).t('profile_error_required_clinical_flags'))),
        );
      return;
    }

    final UserProfile profile = _buildProfile();
    context.read<UserProfileCubit>().saveProfile(profile);
  }

  void _showRecommendations({
    required List<String> recommendations,
    required ProfileRiskAssessment assessment,
  }) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.t('profile_recommendations_title'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  '${l10n.t('profile_score_label')}: ${assessment.score}/100 • ${l10n.t(_levelKey(assessment.level))}',
                ),
                const SizedBox(height: 12),
                ...recommendations.map(
                  (String key) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(l10n.t(key)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.t('profile_recommendations_disclaimer'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _levelKey(ProfileRiskLevel level) {
    switch (level) {
      case ProfileRiskLevel.low:
        return 'profile_risk_level_low';
      case ProfileRiskLevel.medium:
        return 'profile_risk_level_medium';
      case ProfileRiskLevel.high:
        return 'profile_risk_level_high';
      case ProfileRiskLevel.veryHigh:
        return 'profile_risk_level_very_high';
    }
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.profile, required this.assessment});

  final UserProfile profile;
  final ProfileRiskAssessment assessment;

  String _levelKey(ProfileRiskLevel level) {
    switch (level) {
      case ProfileRiskLevel.low:
        return 'profile_risk_level_low';
      case ProfileRiskLevel.medium:
        return 'profile_risk_level_medium';
      case ProfileRiskLevel.high:
        return 'profile_risk_level_high';
      case ProfileRiskLevel.veryHigh:
        return 'profile_risk_level_very_high';
    }
  }

  Color _colorForRisk(ProfileRiskColor color) {
    switch (color) {
      case ProfileRiskColor.green:
        return Colors.green;
      case ProfileRiskColor.yellow:
        return Colors.amber.shade700;
      case ProfileRiskColor.orange:
        return Colors.orange;
      case ProfileRiskColor.red:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String ageText = profile.age?.toString() ?? '--';
    final String contributors = assessment.topContributors.isEmpty
        ? l10n.t('profile_no_main_risks')
        : assessment.topContributors
            .map((RiskContribution item) => '${l10n.t(item.factorKey)} (+${item.points})')
            .join(', ');

    final Color accentColor = _colorForRisk(assessment.color);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.t('profile_summary_title'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('${l10n.t('profile_full_name')}: ${profile.fullName}'),
            Text('${l10n.t('profile_age')}: $ageText'),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Text(
                  '${assessment.score} / 100',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(width: 12),
                Chip(
                  label: Text(l10n.t(_levelKey(assessment.level))),
                  backgroundColor: accentColor.withAlpha(35),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${l10n.t('profile_summary_main_risks')}: $contributors'),
          ],
        ),
      ),
    );
  }
}

class _EmergencyContactControllers {
  _EmergencyContactControllers();

  factory _EmergencyContactControllers.fromContact(EmergencyContact contact) {
    return _EmergencyContactControllers()
      ..name.text = contact.name
      ..phone.text = contact.phoneNumber
      ..relationship.text = contact.relationship ?? '';
  }

  final TextEditingController name = TextEditingController();
  final TextEditingController phone = TextEditingController();
  final TextEditingController relationship = TextEditingController();

  void dispose() {
    name.dispose();
    phone.dispose();
    relationship.dispose();
  }
}
