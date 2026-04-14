import '../entities/profile_risk_assessment.dart';
import '../entities/user_profile.dart';

class ProfileRecommendationsBuilder {
  const ProfileRecommendationsBuilder();

  List<String> build(UserProfile profile, ProfileRiskAssessment assessment) {
    final List<String> keys = <String>[];

    if (profile.isSmoker) {
      keys.add('profile_recommendation_stop_smoking');
    }
    if (profile.physicalActivityLevel == PhysicalActivityLevel.low) {
      keys.add('profile_recommendation_increase_activity');
    }
    if (profile.sleepHours != null && profile.sleepHours! < 7) {
      keys.add('profile_recommendation_sleep_hygiene');
    }
    if (profile.dietQuality == DietQuality.poor) {
      keys.add('profile_recommendation_improve_diet');
    }
    if (profile.hasHypertension) {
      keys.add('profile_recommendation_control_hypertension');
    }
    if (profile.hasDiabetes) {
      keys.add('profile_recommendation_diabetes_self_care');
    }
    if (profile.drinksAlcohol) {
      keys.add('profile_recommendation_reduce_alcohol');
    }
    if (profile.hasHeartDisease || profile.hasPreviousStroke) {
      keys.add('profile_recommendation_cardiology_followup');
    }

    final int majorCount = <bool>[
      profile.hasPreviousStroke,
      profile.hasHypertension,
      profile.hasHeartDisease,
      profile.hasDiabetes,
    ].where((bool value) => value).length;

    if (assessment.hasHighProfileRisk || majorCount >= 2) {
      keys.add('profile_recommendation_urgent_checkup');
    }

    if (keys.isEmpty) {
      keys.add('profile_recommendation_maintain_habits');
    }

    keys.add('profile_recommendation_general_prevention');
    return keys.toSet().toList(growable: false);
  }
}
