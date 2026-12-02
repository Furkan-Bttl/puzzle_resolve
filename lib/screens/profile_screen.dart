import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!authSnapshot.hasData) {
          return const AuthScreen();
        }

        final user = authSnapshot.data!;
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
          builder: (context, docSnapshot) {
            if (!docSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final data = docSnapshot.data!.data() as Map<String, dynamic>? ?? {};
            final username = data['username'] ?? 'Player';
            final streak = data['dailyStreak'] ?? 0;
            final freeze = data['freezeCount'] ?? 0;
            final resolvePoints = Map<String, dynamic>.from(data['resolvePoints'] ?? {});

            return Scaffold(
              appBar: AppBar(
                title: const Text('Profile'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.logout),
                    tooltip: 'Sign Out',
                    onPressed: () => AuthService().signOut(),
                  ),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: Column(
                      children: [
                        const CircleAvatar(radius: 40, child: Icon(Icons.person, size: 40)),
                        const SizedBox(height: 12),
                        Text(username, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                        Text(user.email ?? '', style: const TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Icon(Icons.local_fire_department, color: Colors.orange, size: 32),
                                const SizedBox(height: 8),
                                Text('$streak Days', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                const Text('Daily Streak', style: TextStyle(color: Colors.grey, fontSize: 12)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Icon(Icons.ac_unit, color: Colors.lightBlueAccent, size: 32),
                                const SizedBox(height: 8),
                                Text('$freeze Left', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                const Text('Streak Freeze', style: TextStyle(color: Colors.grey, fontSize: 12)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text('ReSolve Points (RP)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (resolvePoints.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Icon(Icons.sports_esports_outlined, size: 40, color: Colors.grey),
                            SizedBox(height: 12),
                            Text(
                              'No puzzles solved yet',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Try playing your first puzzle to start earning ReSolve Points!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...resolvePoints.entries.map((entry) => Card(
                          child: ListTile(
                            leading: const Icon(Icons.emoji_events, color: Colors.amber),
                            title: Text(entry.key),
                            trailing: Text('${entry.value} RP', style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        )),
                ],
              ),
            );
          },
        );
      },
    );
  }
}