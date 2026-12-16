import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/theme_provider.dart';

/// Whether the user accepted the Terms of Use and Privacy Policy on this
/// device. Bump the key version when the terms change materially so users
/// are asked again.
final termsAcceptedProvider =
    NotifierProvider<TermsAcceptedNotifier, bool>(TermsAcceptedNotifier.new);

class TermsAcceptedNotifier extends Notifier<bool> {
  static const _key = 'accepted_terms_v1';

  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(_key) ?? false;
  }

  Future<void> setAccepted(bool accepted) async {
    state = accepted;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_key, accepted);
  }
}
