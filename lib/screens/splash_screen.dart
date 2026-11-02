import 'dart:io';

import 'package:flutter/material.dart';
import 'package:store_management/screens/login_screen.dart';


class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    _startSplash();
  }

  Future<void> _startSplash() async {
    // একটু সময় দিয়ে Windows TTS চালানো
    await Future.delayed(const Duration(milliseconds: 500));

    await _speakWindows(
      'PLATER AND WELDING SHOP INVENTORY MANAGEMENT SYSTEM SOFWARE',
    );

    // Splash screen মোটামুটি 2.5 সেকেন্ড দেখাবে
    await Future.delayed(const Duration(seconds: 3));

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => LoginScreen()),
    );
  }

  Future<void> _speakWindows(String text) async {
    if (!Platform.isWindows) return;

    try {
      // PowerShell command
      final escapedText = text.replaceAll("'", "''");

      final command =
          '''
Add-Type -AssemblyName System.Speech
\$s = New-Object System.Speech.Synthesis.SpeechSynthesizer
\$s.Volume = 100
\$s.Rate = 0
\$s.Speak('$escapedText')
\$s.Dispose()
''';

      final result = await Process.run('powershell.exe', [
        '-NoProfile',
        '-NonInteractive',
        '-ExecutionPolicy',
        'Bypass',
        '-Command',
        command,
      ]);
    } catch (e) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff006994),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Color(0xff00A6C7),

                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.indigo.withOpacity(0.25),
                    blurRadius: 25,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.inventory_2_outlined,
                color: Colors.white,
                size: 52,
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'Plater & Welding Workshop IMS',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              ' P&W Workshop Inventory Management System Software',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),

            const SizedBox(height: 30),

            SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: Colors.indigo.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
