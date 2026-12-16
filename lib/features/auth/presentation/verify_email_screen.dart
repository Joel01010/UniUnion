import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../domain/repositories/auth_service.dart';
import 'providers/auth_provider.dart';
import 'providers/email_verification_provider.dart';

/// Shown once right after an email/password sign-up, and whenever an
/// unverified user tries to post, chat, report, block or upload.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  /// Seconds before "Resend email" can be used again.
  static const int resendCooldownSeconds = 60;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  int _cooldown = 0;
  bool _checking = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Just signed up: the email went out a moment ago, so wait before
    // offering to send another (Firebase rate-limits these).
    if (ref.read(verifyEmailPromptProvider)) {
      _startCooldown();
      // Show this screen only once after sign-up.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(verifyEmailPromptProvider.notifier).clear();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the mail app: check quietly whether the link was clicked.
    if (state == AppLifecycleState.resumed && !ref.read(isEmailVerifiedProvider)) {
      _check(quiet: true);
    }
  }

  void _startCooldown() {
    _timer?.cancel();
    // Callers rebuild (initState, or setState right after).
    _cooldown = VerifyEmailScreen.resendCooldownSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  void _showSnack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  String _message(Object e) {
    final text = e.toString();
    return text.startsWith('Exception: ') ? text.substring(11) : text;
  }

  Future<void> _resend() async {
    if (_sending || _cooldown > 0) return;
    setState(() => _sending = true);
    try {
      await ref.read(authServiceProvider).sendEmailVerification();
      if (!mounted) return;
      setState(_startCooldown);
      _showSnack('Email sent. Check your inbox and spam folder.');
    } on TooManyRequestsException {
      if (!mounted) return;
      setState(_startCooldown);
      _showSnack('Too many emails sent. Please wait a few minutes and try again.');
    } catch (e) {
      if (mounted) _showSnack(_message(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _check({bool quiet = false}) async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      // Reloads the user and, once verified, refreshes the ID token so the
      // security rules see email_verified.
      final verified = await ref.read(authServiceProvider).reloadUser();
      if (!mounted) return;
      if (verified) {
        ref.read(isEmailVerifiedProvider.notifier).markVerified();
        _showSnack('Email verified. You can now post and chat.');
        _leave();
      } else if (!quiet) {
        _showSnack('Not verified yet. Open the link in the email, then try again.');
      }
    } on TooManyRequestsException {
      if (mounted && !quiet) {
        _showSnack('Too many attempts. Please wait a few minutes and try again.');
      }
    } catch (e) {
      if (mounted && !quiet) _showSnack(_message(e));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/lending');
    }
  }

  Future<void> _useDifferentAccount() async {
    try {
      // The router sends signed-out users to /login.
      await ref.read(authServiceProvider).signOut();
    } catch (e) {
      if (mounted) _showSnack(_message(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = ref.watch(authServiceProvider).currentUser?.email ?? 'your email';
    final verified = ref.watch(isEmailVerifiedProvider);
    final busy = _checking || _sending;

    return Scaffold(
      appBar: AppBar(title: const Text('Verify your email')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: verified
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_outlined, size: 72, color: theme.colorScheme.primary),
                        const SizedBox(height: 24),
                        Text('Your email is verified',
                            style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(onPressed: _leave, child: const Text('Continue')),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.mark_email_unread_outlined,
                            size: 72, color: theme.colorScheme.primary),
                        const SizedBox(height: 24),
                        Text('Check your inbox',
                            style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'We sent a verification link to '),
                            TextSpan(
                              text: email,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const TextSpan(
                                text: '. Open it to confirm this is your college email, '
                                    'then come back and tap "I\'ve verified".'),
                          ]),
                          style: theme.textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Until then you can browse, but you can\'t post, chat, report, '
                          'block or upload photos. Can\'t find it? Check your spam folder.',
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 32),
                        FilledButton(
                          onPressed: busy ? null : () => _check(),
                          child: _checking
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('I\'ve verified'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: busy || _cooldown > 0 ? null : _resend,
                          child: Text(_cooldown > 0
                              ? 'Resend email in ${_cooldown}s'
                              : 'Resend email'),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: busy ? null : _leave,
                          child: const Text('Not now, keep browsing'),
                        ),
                        TextButton(
                          onPressed: busy ? null : _useDifferentAccount,
                          child: const Text('Use a different account'),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
