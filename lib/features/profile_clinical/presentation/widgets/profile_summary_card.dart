import 'package:flutter/material.dart';

import '../../domain/entities/profile_clinical.dart';

class ProfileSummaryCard extends StatelessWidget {
  final ProfileClinical profile;
  const ProfileSummaryCard({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text('${profile.name} ${profile.lastName}'),
        subtitle: Text('Edad: ${profile.age} | Consentimiento: ${profile.consentAccepted}'),
      ),
    );
  }
}
