import 'package:heliolytics/app/data/models/user_profile.dart';

class OnboardingState {
  final bool onboardingComplete;
  final UserProfile? profile;

  const OnboardingState({required this.onboardingComplete, this.profile});
}
