
class DonationEligibilityService {
DonationEligibilityService._();

static final DonationEligibilityService instance =
DonationEligibilityService._();

/// Minimum waiting period after a whole-blood donation.
static const int waitingPeriodDays = 90;

/// Returns the date on which the donor becomes eligible again.
///
/// If the donor has never donated, they are eligible based on
/// this waiting-period rule.
DateTime? nextEligibleDate(DateTime? lastDonation) {
if (lastDonation == null) {
return null;
}

return DateTime(
lastDonation.year,
lastDonation.month,
lastDonation.day,
).add(
const Duration(days: waitingPeriodDays),
);
}

/// Checks whether the donor has completed the waiting period.
bool isEligible(DateTime? lastDonation, {DateTime? today}) {
if (lastDonation == null) {
return true;
}

final currentDate = today ?? DateTime.now();

final currentDay = DateTime(
currentDate.year,
currentDate.month,
currentDate.day,
);

final eligibleDate = nextEligibleDate(lastDonation)!;

return !currentDay.isBefore(eligibleDate);
}

/// Returns the number of days remaining until eligibility.
///
/// Returns zero if the donor is already eligible or has never donated.
int daysUntilEligible(
DateTime? lastDonation, {
DateTime? today,
}) {
if (lastDonation == null) {
return 0;
}

final currentDate = today ?? DateTime.now();

final currentDay = DateTime(
currentDate.year,
currentDate.month,
currentDate.day,
);

final eligibleDate = nextEligibleDate(lastDonation)!;

if (!currentDay.isBefore(eligibleDate)) {
return 0;
}

return eligibleDate.difference(currentDay).inDays;
}
}

