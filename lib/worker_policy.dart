const trades = [
  'Plumber',
  'Electrician',
  'Painter',
  'Cleaner',
  'Carpenter',
  'Driver',
  'AC Technician',
  'Mason',
  'Mechanic'
];
const availabilityOptions = ['Available', 'Busy', 'Offline'];
String availability(Map<String, dynamic> data) {
  final value = data['availability'];
  if (value == null) return 'Available';
  return availabilityOptions.contains(value) ? value : 'Offline';
}

List<String> skillsOf(Map<String, dynamic> data) {
  final skills = data['skills'];
  return skills is List
      ? skills
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .toSet()
          .toList()
      : [];
}

bool visibleWorker(String id, String viewer, Map<String, dynamic> data) =>
    id != viewer &&
    data['workerProfileCompleted'] != false &&
    availability(data) != 'Offline';
String? workerFieldError(String field, String value) {
  final text = value.trim();
  if (text.isEmpty && field != 'about') return 'Please fill in this field';
  if (field == 'age') {
    final age = int.tryParse(text);
    if (age == null || age < 1 || age > 120) {
      return 'Enter a valid age in years';
    }
  }
  if (field == 'experience' &&
      (text.startsWith('-') || double.tryParse(text)?.isFinite == false)) {
    return 'Enter your experience, for example 2 years';
  }
  return null;
}

bool matchesWork(Map<String, dynamic> job, String uid, bool history) =>
    uid.isNotEmpty &&
    job['workerId'] == uid &&
    (history
        ? ['completed', 'cancelled'].contains(job['status'])
        : job['status'] == 'assigned');
