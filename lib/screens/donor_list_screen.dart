 import 'package:flutter/material.dart';

import '../models/donor.dart';
import '../services/donor_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class DonorListScreen extends StatefulWidget {
final String groupId;

const DonorListScreen({
super.key,
required this.groupId,
});

@override
State<DonorListScreen> createState() => _DonorListScreenState();
}

class _DonorListScreenState extends State<DonorListScreen> {
String _bloodGroupFilter = 'All';
bool _availableOnly = false;
String _search = '';

final TextEditingController _searchController =
TextEditingController();

final List<String> _bloodGroups = const [
'All',
'A+',
'A-',
'B+',
'B-',
'AB+',
'AB-',
'O+',
'O-',
];

@override
void dispose() {
_searchController.dispose();
super.dispose();
}

List<Donor> _filterDonors(List<Donor> donors) {
final search = _search.trim().toLowerCase();

return donors.where((donor) {
final matchesBloodGroup = _bloodGroupFilter == 'All' ||
donor.bloodGroup == _bloodGroupFilter;

final matchesAvailability =
!_availableOnly || donor.available;

final matchesSearch = search.isEmpty ||
donor.name.toLowerCase().contains(search) ||
donor.location.toLowerCase().contains(search);

return matchesBloodGroup &&
matchesAvailability &&
matchesSearch;
}).toList();
}

void _updateSearch(String value) {
setState(() {
_search = value;
});
}

void _clearSearch() {
_searchController.clear();

setState(() {
_search = '';
});
}

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: redAppBar('Blood Donors'),
body: SafeArea(
child: Column(
children: [
// Search and filters stay outside StreamBuilder.
Padding(
padding: const EdgeInsets.fromLTRB(
16,
16,
16,
8,
),
child: Column(
children: [
TextField(
controller: _searchController,
decoration: InputDecoration(
hintText: 'Search name or location',
prefixIcon: const Icon(Icons.search),
suffixIcon: _search.isNotEmpty
? IconButton(
onPressed: _clearSearch,
icon: const Icon(Icons.clear),
)
    : null,
border: const OutlineInputBorder(),
),
onChanged: _updateSearch,
),

const SizedBox(height: 12),

Row(
children: [
Expanded(
child: DropdownButtonFormField<String>(
initialValue: _bloodGroupFilter,
decoration: const InputDecoration(
labelText: 'Blood group',
border: OutlineInputBorder(),
),
items: _bloodGroups.map((group) {
return DropdownMenuItem<String>(
value: group,
child: Text(group),
);
}).toList(),
onChanged: (value) {
if (value != null) {
setState(() {
_bloodGroupFilter = value;
});
}
},
),
),

const SizedBox(width: 12),

Expanded(
child: FilterChip(
label: const Text('Available only'),
selected: _availableOnly,
onSelected: (selected) {
setState(() {
_availableOnly = selected;
});
},
avatar: const Icon(
Icons.check_circle_outline,
size: 18,
),
),
),
],
),
],
),
),

// Only the donor results are controlled by StreamBuilder.
Expanded(
child: StreamBuilder<List<Donor>>(
stream: DonorService.instance
    .watchDonors(widget.groupId),
builder: (context, snapshot) {
if (snapshot.hasError) {
return EmptyState(
icon: Icons.error_outline,
message: friendlyError(snapshot.error!),
);
}

if (snapshot.connectionState ==
ConnectionState.waiting) {
return const LoadingView();
}

final allDonors = snapshot.data ?? [];
final donors = _filterDonors(allDonors);

if (donors.isEmpty) {
return const EmptyState(
icon: Icons.bloodtype_outlined,
message: 'No donors match your filters.',
);
}

return Center(
child: ConstrainedBox(
constraints:
const BoxConstraints(maxWidth: 700),
child: ListView.separated(
padding: const EdgeInsets.all(16),
itemCount: donors.length,
separatorBuilder: (_, _) =>
const SizedBox(height: 12),
itemBuilder: (context, index) {
return _DonorCard(
donor: donors[index],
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

class _DonorCard extends StatelessWidget {
final Donor donor;

const _DonorCard({
required this.donor,
});

@override
Widget build(BuildContext context) {
return Container(
padding: const EdgeInsets.all(16),
decoration: cardDecoration(),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
CircleAvatar(
radius: 25,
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
Row(
children: [
Icon(
donor.available
? Icons.check_circle
    : Icons.cancel,
size: 15,
color: donor.available
? Colors.green
    : Colors.grey,
),
const SizedBox(width: 5),
Text(
donor.available
? 'Available to donate'
    : 'Currently unavailable',
style: TextStyle(
fontSize: 13,
color: donor.available
? Colors.green
    : kMuted,
),
),
],
),
],
),
),
],
),

const SizedBox(height: 16),

const Divider(height: 1),

const SizedBox(height: 12),

_InfoRow(
icon: Icons.phone_outlined,
label: 'Phone',
value: donor.phone,
),

const SizedBox(height: 8),

_InfoRow(
icon: Icons.location_on_outlined,
label: 'Location',
value: donor.location,
),

const SizedBox(height: 8),

_InfoRow(
icon: Icons.favorite_outline,
label: 'Donations',
value: donor.donationCount.toString(),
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
