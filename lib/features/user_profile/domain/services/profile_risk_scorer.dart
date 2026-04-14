import '../entities/profile_risk_assessment.dart';
import '../entities/user_profile.dart';

class ProfileRiskScorer {
  const ProfileRiskScorer();

  ProfileRiskAssessment calculate(UserProfile profile, {DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    final List<RiskContribution> contributions = <RiskContribution>[];

    void add(String key, int points) {
      if (points > 0) {
        contributions.add(RiskContribution(factorKey: key, points: points));
      }
    }

    add('profile_factor_age', _agePoints(profile, reference));
    add('profile_factor_hypertension', profile.hasHypertension ? 15 : 0);
    add('profile_factor_diabetes', profile.hasDiabetes ? 10 : 0);
    add('profile_factor_heart_disease', profile.hasHeartDisease ? 10 : 0);
    add('profile_factor_previous_stroke', profile.hasPreviousStroke ? 25 : 0);
    add('profile_factor_smoker', profile.isSmoker ? 10 : 0);
    add('profile_factor_high_cholesterol', profile.hasHighCholesterol ? 8 : 0);
    add('profile_factor_alcohol', profile.drinksAlcohol ? 5 : 0);
    add('profile_factor_physical_activity', _physicalActivityPoints(profile.physicalActivityLevel));
    add('profile_factor_sleep', _sleepPoints(profile.sleepHours));
    add('profile_factor_diet', _dietPoints(profile.dietQuality));

    final int rawScore = contributions.fold<int>(0, (int sum, RiskContribution item) => sum + item.points);
    final int clampedScore = rawScore.clamp(0, 100);

    contributions.sort((RiskContribution a, RiskContribution b) => b.points.compareTo(a.points));
    final List<RiskContribution> topContributors = contributions.take(5).toList(growable: false);

    return ProfileRiskAssessment(
      score: clampedScore,
      level: _levelForScore(clampedScore),
      color: _colorForScore(clampedScore),
      topContributors: topContributors,
    );
  }

  int _agePoints(UserProfile profile, DateTime now) {
    final int age = profile.age ?? _calculateAgeFromBirthDate(profile.birthDate, now);

    if (age < 35) return 0;
    if (age <= 44) return 5;
    if (age <= 54) return 10;
    if (age <= 64) return 15;
    return 20;
  }

  int _calculateAgeFromBirthDate(DateTime? birthDate, DateTime now) {
    if (birthDate == null) {
      return 0;
    }

    int age = now.year - birthDate.year;
    final bool birthdayPending =
        now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day);
    if (birthdayPending) {
      age--;
    }

    return age;
  }

  int _physicalActivityPoints(PhysicalActivityLevel level) {
    switch (level) {
      case PhysicalActivityLevel.low:
        return 8;
      case PhysicalActivityLevel.medium:
        return 3;
      case PhysicalActivityLevel.high:
        return 0;
    }
  }

  int _sleepPoints(double? sleepHours) {
    if (sleepHours == null) {
      return 0;
    }
    if (sleepHours < 6) {
      return 5;
    }
    if (sleepHours <= 7) {
      return 2;
    }
    return 0;
  }

  int _dietPoints(DietQuality quality) {
    switch (quality) {
      case DietQuality.poor:
        return 7;
      case DietQuality.intermediate:
        return 3;
      case DietQuality.healthy:
        return 0;
    }
  }

  ProfileRiskLevel _levelForScore(int score) {
    if (score <= 24) {
      return ProfileRiskLevel.low;
    }
    if (score <= 49) {
      return ProfileRiskLevel.medium;
    }
    if (score <= 74) {
      return ProfileRiskLevel.high;
    }
    return ProfileRiskLevel.veryHigh;
  }

  ProfileRiskColor _colorForScore(int score) {
    if (score <= 24) {
      return ProfileRiskColor.green;
    }
    if (score <= 49) {
      return ProfileRiskColor.yellow;
    }
    if (score <= 74) {
      return ProfileRiskColor.orange;
    }
    return ProfileRiskColor.red;
  }
}
