import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Shown to a new user until they open the link in the verification email.
class VerifyEmailScreen extends StatefulWidget {
  /// Called once the email is confirmed, so the app can open Home.
  final VoidCallback onVerified;

  const VerifyEmailScreen({super.key, required this.onVerified});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  Timer? _poll;
  Timer? _cooldownTimer;
  bool _checking = false;
  bool _sending = false;
  int _cooldown = 0;

  @override
  void initState() {
    super.initState();
    // Check quietly every few seconds, so Home opens as soon as the link
    // has been tapped.
    _poll = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _check(silent: true),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _check({bool silent = false}) async {
    if (_checking) return;

    _checking = true;
    if (!silent) setState(() {});

    try {
      final verified = await AuthService.instance.refreshEmailVerified();

      if (!mounted) return;

      if (verified) {
        widget.onVerified();
        return;
      }

      if (!silent) {
        showMessage(
          context,
          'Not verified yet. Open the link in your email first.',
        );
      }
    } catch (e) {
      if (mounted && !silent) showMessage(context, friendlyError(e));
    } finally {
      _checking = false;
      if (mounted && !silent) setState(() {});
    }
  }

  Future<void> _resend() async {
    if (_sending || _cooldown > 0) return;

    setState(() => _sending = true);

    try {
      await AuthService.instance.sendVerificationEmail();

      if (!mounted) return;

      showMessage(context, 'Verification email sent. Check spam too.');

      setState(() => _cooldown = 60);

      _cooldownTimer?.cancel();
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || _cooldown <= 1) {
          timer.cancel();
          if (mounted) setState(() => _cooldown = 0);
          return;
        }

        setState(() => _cooldown--);
      });
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _logOut() async {
    await AuthService.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';

    return Scaffold(
      appBar: redAppBar('Verify your email'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(
                      color: kRedLight,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.mark_email_unread_outlined,
                      size: 44,
                      color: kRed,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Check your inbox',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: kText,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'We sent a verification link to\n$email\n\n'
                    'Open the link, then come back to this screen. '
                    'If you cannot find the email, check your spam folder.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: kMuted, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: _checking ? null : () => _check(),
                      child: _checking
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              "I've verified my email",
                              style: TextStyle(fontSize: 16),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      onPressed:
                          (_sending || _cooldown > 0) ? null : _resend,
                      child: Text(
                        _cooldown > 0
                            ? 'Resend email (${_cooldown}s)'
                            : 'Resend email',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _logOut,
                    child: const Text('Log out'),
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
