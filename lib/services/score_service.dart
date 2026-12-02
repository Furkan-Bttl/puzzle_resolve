import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ScoreService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<bool> addResolvePoints(String puzzleName, int points) async {
    final user = _auth.currentUser;
    if (user == null) return false; // Guest user

    await _firestore.collection('users').doc(user.uid).set({
      'resolvePoints': {
        puzzleName: FieldValue.increment(points),
      },
    }, SetOptions(merge: true));

    return true;
  }
}