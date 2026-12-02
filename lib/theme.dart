import 'package:flutter/material.dart';

// ---------- Colors ----------
const Color kRed = Color(0xFFB71C1C);
const Color kRedLight = Color(0xFFFDECEA);
const Color kText = Color(0xFF2B2B2B);
const Color kMuted = Color(0xFF6B6B6B);
const Color kBg = Color(0xFFF7F7F9);
const Color kGreen = Color(0xFF2E7D32);
const Color kGreenLight = Color(0xFFE8F5E9);
const Color kOrange = Color(0xFFE65100);
const Color kOrangeLight = Color(0xFFFFF3E0);
const Color kShadow = Color(0x14000000);

const List<String> kBloodGroups = [
  'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-',
];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kRed)
      .copyWith(primary: kRed, onPrimary: Colors.white);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
  );
}

/// White rounded card with a soft shadow, used across all screens.
BoxDecoration cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    boxShadow: const [
      BoxShadow(color: kShadow, blurRadius: 10, offset: Offset(0, 3)),
    ],
  );
}
