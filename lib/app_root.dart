import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/verify_email_screen.dart';
import 'services/auth_service.dart';
import 'theme.dart';
import 'widgets/common.dart';

/// Shows the splash, then Login or Home depending on whether the user is logged in.
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  bool _splash = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _splash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_splash) return const _SplashView();

    return ValueListenableBuilder<bool>(
      valueListenable: AuthService.instance.registering,
      builder: (context, busy, _) {
        if (busy) {
          return const Scaffold(
              body: LoadingView(message: 'Creating your account...'));
        }
        return StreamBuilder<User?>(
          stream: AuthService.instance.authChanges,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: LoadingView());
            }
            if (snap.data == null) return const LoginScreen();
            if (AuthService.instance.needsEmailVerification) {
              return VerifyEmailScreen(
                onVerified: () {
                  if (mounted) setState(() {});
                },
              );
            }
            return const HomeScreen();
          },
        );
      },
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kRed,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 110,
                height: 110,
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: const Icon(Icons.bloodtype, size: 64, color: kRed),
              ),
              const SizedBox(height: 24),
              const Text('BloodLink',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1)),
              const SizedBox(height: 8),
              const Text('Donor groups that stay in sync',
                  style: TextStyle(color: Colors.white, fontSize: 15)),
              const SizedBox(height: 40),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
