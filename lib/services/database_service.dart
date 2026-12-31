import 'package:cloud_firestore/cloud_firestore.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Create user profile after registration

  Future<void> createUserProfile({
    required String uid,
    required String name,
    required String phone,
    required String email,
  }) async {
    await _db.collection('users').doc(uid).set({
      'name': name,

      'phone': phone,

      'email': email,

      // User roles

      'roles': [],

      // Current selected role

      'activeRole': "",

      // Customer profile

      'profileCompleted': false,

      // Worker profile

      'workerProfileCompleted': false,

      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Save worker profile

  Future<void> updateWorkerProfile({
    required String uid,
    required String name,
    required String age,
    required List<String> skills,
    required String experience,
    required String location,
    required String about,
    required String availability,
    required GeoPoint? servicePoint,
    String? workerPhoto,
  }) async {
    final batch = _db.batch();
    batch.set(
        _db.collection('workers').doc(uid),
        {
          'name': name,
          'role': 'worker',
          'workerProfileCompleted': true,
          'skills': skills,
          'experience': experience,
          'location': location,
          'about': about,
          'availability': availability,
          'servicePoint': servicePoint ?? FieldValue.delete(),
          if (workerPhoto != null)
            'workerPhoto':
                workerPhoto.isEmpty ? FieldValue.delete() : workerPhoto,
        },
        SetOptions(merge: true));
    batch.set(
        _db.collection('users').doc(uid),
        {
          'name': name,

          // Add worker role

          'roles': FieldValue.arrayUnion(['worker']),

          // Current active role

          'activeRole': 'worker',

          // Worker old role support

          'role': 'worker',

          if (workerPhoto != null)
            'workerPhoto':
                workerPhoto.isEmpty ? FieldValue.delete() : workerPhoto,
          'age': age,

          'skills': skills,

          'experience': experience,

          'location': location,

          'about': about, 'availability': availability,
          'servicePoint': servicePoint ?? FieldValue.delete(),

          // Worker completed

          'workerProfileCompleted': true,

          'profileCompleted': true,

          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(
          merge: true,
        ));
    await batch.commit();
  }

  // Add customer role without removing worker

  Future<void> updateCustomerRole(String uid) async {
    await _db.collection('users').doc(uid).set(
        {
          'roles': FieldValue.arrayUnion(['customer']),
          'activeRole': 'customer',
          'profileCompleted': true,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(
          merge: true,
        ));
  }

  // Change active role only

  Future<void> changeActiveRole({
    required String uid,
    required String role,
  }) async {
    await _db.collection('users').doc(uid).update({
      'activeRole': role,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Check worker profile exists

  Future<bool> hasWorkerProfile(String uid) async {
    DocumentSnapshot<Map<String, dynamic>> doc =
        await _db.collection('users').doc(uid).get();

    if (!doc.exists) {
      return false;
    }

    final data = doc.data();

    if (data == null) {
      return false;
    }

    final roles = data['roles'];

    bool hasWorkerRole = roles is List && roles.contains('worker');

    bool profileCompleted = data['workerProfileCompleted'] == true;

    return (hasWorkerRole && profileCompleted) ||
        (data['role'] == 'worker' && data['workerProfileCompleted'] != false);
  }
}
