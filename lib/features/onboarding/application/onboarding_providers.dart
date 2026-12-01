import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _seenKey = 'onboardingSeen';

/// Whether the first-launch intro has been completed: null while loading.
/// If the phone cannot report it, the intro is treated as seen so it never
/// blocks the app.
class OnboardingController extends Notifier<bool?> {
  @override
  bool? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      state = preferences.getBool(_seenKey) ?? false;
    } on Object catch (error) {
      debugPrint('Onboarding state unavailable: $error');
      state = true;
    }
  }

  Future<void> complete() async {
    state = true;
    try {
      await (await SharedPreferences.getInstance()).setBool(_seenKey, true);
    } on Object catch (error) {
      debugPrint('Could not save onboarding state: $error');
    }
  }
}

final onboardingSeenProvider = NotifierProvider<OnboardingController, bool?>(
  OnboardingController.new,
);
