class BloodCompatibilityService {
  BloodCompatibilityService._();

  static final BloodCompatibilityService instance =
  BloodCompatibilityService._();

  static const Map<String, List<String>> _compatibleDonors = {
    'A+': ['A+', 'A-', 'O+', 'O-'],
    'A-': ['A-', 'O-'],
    'B+': ['B+', 'B-', 'O+', 'O-'],
    'B-': ['B-', 'O-'],
    'AB+': [
      'A+',
      'A-',
      'B+',
      'B-',
      'AB+',
      'AB-',
      'O+',
      'O-',
    ],
    'AB-': ['A-', 'B-', 'AB-', 'O-'],
    'O+': ['O+', 'O-'],
    'O-': ['O-'],
  };

  List<String> compatibleDonorGroups(
      String recipientBloodGroup,
      ) {
    return _compatibleDonors[recipientBloodGroup] ?? [];
  }

  bool isCompatible({
    required String donorBloodGroup,
    required String recipientBloodGroup,
  }) {
    final compatibleGroups =
    compatibleDonorGroups(recipientBloodGroup);

    return compatibleGroups.contains(donorBloodGroup);
  }
}