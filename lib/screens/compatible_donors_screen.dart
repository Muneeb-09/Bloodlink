
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/donor.dart';
import '../services/blood_compatibility_service.dart';
import '../services/donation_eligibility_service.dart';
import '../services/donor_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CompatibleDonorsScreen extends StatefulWidget {
final String groupId;
final String bloodGroup;
final String initialLocation;

const CompatibleDonorsScreen({
super.key,
required this.groupId,
required this.bloodGroup,
this.initialLocation = '',
});

@override
State<CompatibleDonorsScreen> createState() =>
_CompatibleDonorsScreenState();
}

class _CompatibleDonorsScreenState
extends State<CompatibleDonorsScreen> {
late final TextEditingController _locationController;

String _locationFilter = '';

@override
void initState() {
super.initState();

_locationFilter = widget.initialLocation.trim();

_locationController = TextEditingController(
text: _locationFilter,
);
}

List<Donor> _filterCompatibleDonors(
List<Donor> donors,
) {
final compatibleGroups =
BloodCompatibilityService.instance
    .compatibleDonorGroups(widget.bloodGroup);

return donors.where((donor) {
final hasCompatibleBloodGroup =
compatibleGroups.contains(donor.bloodGroup);

final isAvailable = donor.available;

final isEligible =
DonationEligibilityService.instance.isEligible(
donor.lastDonation,
);

final matchesLocation = _locationFilter.isEmpty ||
donor.location.toLowerCase().contains(
_locationFilter.toLowerCase(),
);

return hasCompatibleBloodGroup &&
isAvailable &&
isEligible &&
matchesLocation;
}).toList();
}

@override
void dispose() {
_locationController.dispose();
super.dispose();
}

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: redAppBar('Compatible Donors'),
body: SafeArea(
child: Column(
children: [
Padding(
padding: const EdgeInsets.fromLTRB(
16,
16,
16,
8,
),
child: TextField(
controller: _locationController,
decoration: InputDecoration(
labelText: 'Search by location',
hintText:
'e.g. Islamabad, G-10, Rawalpindi',
prefixIcon: const Icon(
Icons.location_on_outlined,
),
suffixIcon: _locationFilter.isNotEmpty
? IconButton(
onPressed: () {
_locationController.clear();

setState(() {
_locationFilter = '';
});
},
icon: const Icon(Icons.clear),
)
    : null,
border: const OutlineInputBorder(),
),
onChanged: (value) {
setState(() {
_locationFilter = value.trim();
});
},
),
),
Expanded(
child: StreamBuilder<List<Donor>>(
stream: DonorService.instance.watchDonors(
widget.groupId,
),
builder: (context, snapshot) {
if (snapshot.hasError) {
return EmptyState(
icon: Icons.error_outline,
message: friendlyError(
snapshot.error!,
),
);
}

if (snapshot.connectionState ==
ConnectionState.waiting) {
return const LoadingView();
}

final donors = _filterCompatibleDonors(
snapshot.data ?? [],
);

if (donors.isEmpty) {
return EmptyState(
icon: Icons.people_outline,
message: _locationFilter.isNotEmpty
? 'No compatible and eligible donors found in "$_locationFilter". Clear the location search or try another location.'
    : 'No compatible and eligible donors are currently available for ${widget.bloodGroup} blood.',
);
}

return Center(
child: ConstrainedBox(
constraints: const BoxConstraints(
maxWidth: 700,
),
child: ListView.separated(
padding: const EdgeInsets.all(16),
itemCount: donors.length,
separatorBuilder: (_, _) =>
const SizedBox(height: 12),
itemBuilder: (context, index) {
return _CompatibleDonorCard(
donor: donors[index],
bloodGroup: widget.bloodGroup,
);
},
),
),
);
},
),
),
],
),
),
);
}
}

class _CompatibleDonorCard extends StatelessWidget {
final Donor donor;
final String bloodGroup;

const _CompatibleDonorCard({
required this.donor,
required this.bloodGroup,
});

Future<void> _callDonor(
BuildContext context,
) async {
final phone = donor.phone.trim();

if (phone.isEmpty) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text(
'This donor has not provided a phone number.',
),
),
);
return;
}

final uri = Uri(
scheme: 'tel',
path: phone,
);

try {
final launched = await launchUrl(uri);

if (!context.mounted) return;

if (!launched) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text(
'Could not open the phone dialer.',
),
),
);
}
} catch (e) {
if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text(
'Could not call donor: $e',
),
),
);
}
}

String _whatsappPhoneNumber(String phone) {
var number = phone.trim();

number = number.replaceAll(
RegExp(r'[\s\-\(\)]'),
'',
);

if (number.startsWith('+')) {
number = number.substring(1);
}

if (number.startsWith('00')) {
number = number.substring(2);
}

if (number.startsWith('0')) {
number = '92${number.substring(1)}';
}

return number;
}

Future<void> _messageOnWhatsApp(
BuildContext context,
) async {
final phone = donor.phone.trim();

if (phone.isEmpty) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text(
'This donor has not provided a phone number.',
),
),
);
return;
}

final whatsappNumber = _whatsappPhoneNumber(phone);

if (!RegExp(r'^\d{10,15}$')
    .hasMatch(whatsappNumber)) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text(
'The donor phone number is not valid. Please check the saved number.',
),
),
);
return;
}

final message = Uri.encodeComponent(
'Assalamualaikum, I found your donor profile on BloodLink. '
'I need $bloodGroup blood and would like to discuss the blood donation request with you.',
);

final uri = Uri.parse(
'https://wa.me/$whatsappNumber?text=$message',
);

try {
final launched = await launchUrl(
uri,
mode: LaunchMode.externalApplication,
);

if (!context.mounted) return;

if (!launched) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text(
'Could not open WhatsApp.',
),
),
);
}
} catch (e) {
if (!context.mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text(
'Could not open WhatsApp: $e',
),
),
);
}
}

String _formatDate(DateTime date) {
final day = date.day.toString().padLeft(2, '0');
final month = date.month.toString().padLeft(2, '0');

return '$day/$month/${date.year}';
}

@override
Widget build(BuildContext context) {
final nextEligibleDate =
DonationEligibilityService.instance.nextEligibleDate(
donor.lastDonation,
);

return Container(
padding: const EdgeInsets.all(16),
decoration: cardDecoration(),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
CircleAvatar(
radius: 28,
backgroundColor: kRedLight,
child: Text(
donor.bloodGroup,
style: const TextStyle(
color: kRed,
fontWeight: FontWeight.bold,
),
),
),
const SizedBox(width: 14),
Expanded(
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Text(
donor.name,
style: const TextStyle(
fontSize: 17,
fontWeight: FontWeight.bold,
color: kText,
),
),
const SizedBox(height: 4),
Container(
padding: const EdgeInsets.symmetric(
horizontal: 8,
vertical: 4,
),
decoration: BoxDecoration(
color: Colors.green.withValues(
alpha: 0.12,
),
borderRadius:
BorderRadius.circular(8),
),
child: const Text(
'AVAILABLE',
style: TextStyle(
color: Colors.green,
fontSize: 11,
fontWeight: FontWeight.bold,
),
),
),
],
),
),
],
),
const SizedBox(height: 14),
const Divider(height: 1),
const SizedBox(height: 12),
_InfoRow(
icon: Icons.location_on_outlined,
label: 'Location',
value: donor.location,
),
const SizedBox(height: 8),
_InfoRow(
icon: Icons.phone_outlined,
label: 'Phone',
value: donor.phone,
),
const SizedBox(height: 8),
_InfoRow(
icon: Icons.favorite_outline,
label: 'Donations',
value: donor.donationCount.toString(),
),
const SizedBox(height: 8),
_InfoRow(
icon: Icons.calendar_today_outlined,
label: 'Last donation',
value: donor.lastDonation == null
? 'Not provided'
    : _formatDate(donor.lastDonation!),
),
if (nextEligibleDate != null) ...[
const SizedBox(height: 8),
_InfoRow(
icon: Icons.event_available_outlined,
label: 'Next eligible date',
value: _formatDate(nextEligibleDate),
),
],
const SizedBox(height: 14),
SizedBox(
width: double.infinity,
child: FilledButton.icon(
onPressed: () {
_callDonor(context);
},
icon: const Icon(
Icons.phone_outlined,
),
label: const Text('Call Donor'),
),
),
const SizedBox(height: 10),
SizedBox(
width: double.infinity,
child: OutlinedButton.icon(
onPressed: () {
_messageOnWhatsApp(context);
},
icon: const Icon(
Icons.chat_outlined,
),
label: const Text('WhatsApp Donor'),
),
),
],
),
);
}
}

class _InfoRow extends StatelessWidget {
final IconData icon;
final String label;
final String value;

const _InfoRow({
required this.icon,
required this.label,
required this.value,
});

@override
Widget build(BuildContext context) {
return Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const SizedBox(width: 2),
Icon(
icon,
size: 19,
color: kMuted,
),
const SizedBox(width: 10),
Text(
'$label: ',
style: const TextStyle(
fontWeight: FontWeight.w600,
color: kText,
),
),
Expanded(
child: Text(
value.isEmpty ? 'Not provided' : value,
style: const TextStyle(
color: kMuted,
),
),
),
],
);
}
}

