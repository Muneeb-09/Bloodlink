
import 'package:flutter/material.dart';

import '../services/donor_service.dart';

class DonorProfileScreen extends StatefulWidget {
final String groupId;

const DonorProfileScreen({
super.key,
required this.groupId,
});

@override
State<DonorProfileScreen> createState() => _DonorProfileScreenState();
}

class _DonorProfileScreenState extends State<DonorProfileScreen> {
final _formKey = GlobalKey<FormState>();

final _nameController = TextEditingController();
final _phoneController = TextEditingController();
final _locationController = TextEditingController();

String _bloodGroup = 'A+';
bool _available = true;
DateTime? _lastDonation;
bool _loading = true;
bool _saving = false;

final List<String> _bloodGroups = const [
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
void initState() {
super.initState();
_loadProfile();
}

Future<void> _loadProfile() async {
final groupId = widget.groupId;

if (groupId.isEmpty) {
if (mounted) {
setState(() => _loading = false);
}
return;
}

try {
final donor = await DonorService.instance.getMyDonor(groupId);

if (donor != null) {
_nameController.text = donor.name;
_phoneController.text = donor.phone;
_locationController.text = donor.location;

_bloodGroup = donor.bloodGroup.isNotEmpty
? donor.bloodGroup
    : 'A+';

_available = donor.available;
_lastDonation = donor.lastDonation;
}
} catch (e) {
if (mounted) {
ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text('Could not load donor profile: $e'),
),
);
}
}

if (mounted) {
setState(() => _loading = false);
}
}

Future<void> _pickLastDonation() async {
final picked = await showDatePicker(
context: context,
initialDate: _lastDonation ?? DateTime.now(),
firstDate: DateTime(2000),
lastDate: DateTime.now(),
);

if (picked != null && mounted) {
setState(() {
_lastDonation = picked;
});
}
}

Future<void> _save() async {
if (!_formKey.currentState!.validate()) {
return;
}

final groupId = widget.groupId;

if (groupId.isEmpty) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text('Invalid group. Please go back and try again.'),
),
);
return;
}

setState(() => _saving = true);

try {
await DonorService.instance.saveDonor(
groupId: groupId,
name: _nameController.text,
bloodGroup: _bloodGroup,
phone: _phoneController.text,
location: _locationController.text,
available: _available,
lastDonation: _lastDonation,
);

if (!mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text('Donor profile saved successfully.'),
),
);

Navigator.pop(context);
} catch (e) {
if (!mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content: Text('Could not save donor profile: $e'),
),
);
} finally {
if (mounted) {
setState(() => _saving = false);
}
}
}

@override
void dispose() {
_nameController.dispose();
_phoneController.dispose();
_locationController.dispose();
super.dispose();
}

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: AppBar(
title: const Text('Become a Donor'),
),
body: _loading
? const Center(
child: CircularProgressIndicator(),
)
    : SafeArea(
child: SingleChildScrollView(
padding: const EdgeInsets.all(20),
child: Form(
key: _formKey,
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Text(
'Donor Information',
style: TextStyle(
fontSize: 24,
fontWeight: FontWeight.bold,
),
),
const SizedBox(height: 8),
Text(
'Add your information so group members can find you when blood is needed.',
style: TextStyle(
color: Colors.grey.shade600,
),
),
const SizedBox(height: 24),

TextFormField(
controller: _nameController,
decoration: const InputDecoration(
labelText: 'Full name',
border: OutlineInputBorder(),
prefixIcon: Icon(Icons.person_outline),
),
validator: (value) {
if (value == null || value.trim().isEmpty) {
return 'Please enter your name';
}
return null;
},
),

const SizedBox(height: 16),

DropdownButtonFormField<String>(
initialValue: _bloodGroup,
decoration: const InputDecoration(
labelText: 'Blood group',
border: OutlineInputBorder(),
prefixIcon: Icon(Icons.bloodtype_outlined),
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
_bloodGroup = value;
});
}
},
),

const SizedBox(height: 16),

TextFormField(
controller: _phoneController,
keyboardType: TextInputType.phone,
decoration: const InputDecoration(
labelText: 'Phone number',
border: OutlineInputBorder(),
prefixIcon: Icon(Icons.phone_outlined),
),
validator: (value) {
if (value == null || value.trim().isEmpty) {
return 'Please enter your phone number';
}
return null;
},
),

const SizedBox(height: 16),

TextFormField(
controller: _locationController,
decoration: const InputDecoration(
labelText: 'Location',
hintText: 'e.g. Islamabad',
border: OutlineInputBorder(),
prefixIcon: Icon(Icons.location_on_outlined),
),
validator: (value) {
if (value == null || value.trim().isEmpty) {
return 'Please enter your location';
}
return null;
},
),

const SizedBox(height: 20),

SwitchListTile(
contentPadding: EdgeInsets.zero,
title: const Text(
'Available to donate',
style: TextStyle(
fontWeight: FontWeight.w600,
),
),
subtitle: Text(
_available
? 'You are currently available.'
    : 'You are currently unavailable.',
),
value: _available,
onChanged: (value) {
setState(() {
_available = value;
});
},
),

const SizedBox(height: 12),

ListTile(
contentPadding: EdgeInsets.zero,
leading: const Icon(
Icons.calendar_today_outlined,
),
title: const Text('Last donation'),
subtitle: Text(
_lastDonation == null
? 'Not provided'
    : '${_lastDonation!.day.toString().padLeft(2, '0')}/'
'${_lastDonation!.month.toString().padLeft(2, '0')}/'
'${_lastDonation!.year}',
),
trailing: TextButton(
onPressed: _pickLastDonation,
child: const Text('Select'),
),
),

const SizedBox(height: 28),

SizedBox(
width: double.infinity,
height: 52,
child: ElevatedButton(
onPressed: _saving ? null : _save,
child: _saving
? const SizedBox(
width: 22,
height: 22,
child: CircularProgressIndicator(
strokeWidth: 2,
),
)
    : const Text(
'Save Donor Profile',
style: TextStyle(
fontSize: 16,
fontWeight: FontWeight.bold,
),
),
),
),
],
),
),
),
),
);
}
}

