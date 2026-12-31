import 'bidding_time.dart';

String? profileError(String name, String phone) {
  if (name.trim().isEmpty || name.trim().length > 100) {
    return 'Enter your name (up to 100 characters).';
  }
  if (!RegExp(r'^\+?[0-9]{7,15}$')
      .hasMatch(phone.replaceAll(RegExp(r'[\s()-]'), ''))) {
    return 'Enter a phone number with 7 to 15 digits.';
  }
  return null;
}

String? selectedRole(Map<String, dynamic> data) {
  final role = data['activeRole'] ?? data['role'];
  if (role == 'customer') return 'customer';
  if (role == 'worker' &&
      (data['workerProfileCompleted'] == true ||
          (data['role'] == 'worker' &&
              data['workerProfileCompleted'] == null))) {
    return 'worker';
  }
  return null;
}

bool canCloseJob(String uid, Map<String, dynamic> job, String target) {
  if (expired(job) || uid.isEmpty || uid != job['customerId']) return false;
  return (job['status'] == 'open' && target == 'cancelled') ||
      (job['status'] == 'assigned' &&
          (target == 'completed' || target == 'cancelled'));
}

bool validBudget(String input) =>
    input.trim().isEmpty ||
    (RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input.trim()) &&
        (double.tryParse(input.trim()) ?? 0) > 0);

bool isClosed(Object? status) =>
    status == 'expired' || status == 'completed' || status == 'cancelled';
