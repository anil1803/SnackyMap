import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'location_gate.dart';
import 'phone_auth_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        final user = snap.data;
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (user == null) {
          return const PhoneAuthScreen();
        }

        return const LocationGate();
      },
    );
  }
}
