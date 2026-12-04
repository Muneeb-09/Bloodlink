/// Accounts created AFTER this moment must verify their email before they
/// can use the app. Older accounts are not asked, so existing test and demo
/// accounts keep working. Set it to DateTime.utc(2000) to require
/// verification for every account.
///
/// Currently: 4 Dec 2026, 20:30 Pakistan time.
final DateTime kVerifyAccountsCreatedAfter = DateTime.utc(2000);