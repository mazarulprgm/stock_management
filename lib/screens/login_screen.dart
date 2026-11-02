import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../main.dart';
import 'main_nav.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  late AnimationController _animationController;

  bool loading = false;
  bool obscurePassword = true;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    // বর্তমানে Supabase session থাকলে email field-এ দেখাবে
    final currentUser = supabase.auth.currentUser;

    if (currentUser != null && currentUser.email != null) {
      emailCtrl.text = currentUser.email!;
    }
  }

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    _animationController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOGIN
  // ============================================================

  Future<void> login() async {
    final email = emailCtrl.text.trim();
    final password = passCtrl.text;

    if (email.isEmpty) {
      showMessage('Please enter your email address.', isError: true);
      return;
    }

    if (password.isEmpty) {
      showMessage('Please enter your password.', isError: true);
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      loading = true;
    });

    try {
      await supabase.auth.signInWithPassword(email: email, password: password);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainNav()),
      );
    } catch (e) {
      if (!mounted) return;

      showMessage(
        'Login failed. Please check your email and password.',
        isError: true,
      );

      debugPrint('LOGIN ERROR: $e');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                color: Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: isError
              ? Colors.red.shade700
              : Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // ======================================================
          // ENGINEERING OCEAN BACKGROUND
          // ======================================================

          Positioned.fill(
            child: AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                return CustomPaint(
                  painter: EngineeringOceanPainter(
                    animationValue: _animationController.value,
                  ),
                );
              },
            ),
          ),

          // ======================================================
          // DARK OVERLAY
          // ======================================================
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.08),
                    Colors.blue.shade900.withOpacity(0.12),
                    Colors.black.withOpacity(0.22),
                  ],
                ),
              ),
            ),
          ),

          // ======================================================
          // LOGIN CONTENT
          // ======================================================
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 30,
                ),
                child: Column(
                  children: [
                    Text(
                      'BN DOCKYARD MONGLA (ADHOC)',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 8,
                        wordSpacing: 15,
                        color: Colors.white,
                        height: 1.3,
                        shadows: [
                          Shadow(
                            color: Colors.black54,
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                    ),

                    _buildLoginCard(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // LOGIN CARD
  // ============================================================

  Widget _buildLoginCard() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 470),
      margin: const EdgeInsets.all(10),
      padding: const EdgeInsets.fromLTRB(30, 30, 30, 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xffe8fbff).withOpacity(0.96),
            const Color(0xffd5f4fa).withOpacity(0.94),
            const Color(0xffbceaf2).withOpacity(0.92),
          ],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.90), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.28),
            blurRadius: 40,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Column(
        children: [
          // ====================================================
          // LOGO
          // ====================================================

          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff006d9c), Color(0xff00a9b8)],
              ),
              borderRadius: BorderRadius.circular(25),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xff008ca8).withOpacity(0.30),
                  blurRadius: 20,
                  offset: const Offset(0, 9),
                ),
              ],
            ),
            child: const Icon(
              Icons.directions_boat,
              color: Colors.white,
              size: 44,
            ),
          ),

          const SizedBox(height: 17),

          const Text(
            'Workshop IMS',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xff063b63),
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            'Workshop Inventory Management System',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.blueGrey.shade700,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 17),

          // ====================================================
          // ENGINEERING DIVIDER
          // ====================================================
          Row(
            children: [
              Expanded(
                child: Container(height: 1, color: Colors.cyan.shade300),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.anchor, color: Color(0xff008ba8), size: 20),
              ),
              Expanded(
                child: Container(height: 1, color: Colors.cyan.shade300),
              ),
            ],
          ),

          const SizedBox(height: 22),

          // ====================================================
          // EMAIL
          // ====================================================
          _buildInputField(
            controller: emailCtrl,
            label: 'Email Address',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
          ),

          const SizedBox(height: 15),

          // ====================================================
          // PASSWORD
          // ====================================================
          _buildInputField(
            controller: passCtrl,
            label: 'Password',
            icon: Icons.lock_outline,
            obscureText: obscurePassword,
            suffixIcon: IconButton(
              tooltip: obscurePassword ? 'Show password' : 'Hide password',
              onPressed: () {
                setState(() {
                  obscurePassword = !obscurePassword;
                });
              },
              icon: Icon(
                obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: const Color(0xff00799b),
              ),
            ),
          ),

          const SizedBox(height: 22),

          // ====================================================
          // LOGIN BUTTON
          // ====================================================
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: loading ? null : login,
              style: ElevatedButton.styleFrom(
                elevation: 8,
                backgroundColor: const Color(0xff008fa8),
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xff008fa8)
                    .withOpacity(0.55),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: loading
                  ? const SizedBox(
                      width: 23,
                      height: 23,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.login, size: 22),
                        SizedBox(width: 10),
                        Text(
                          'Login',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
            ),
          ),

          const SizedBox(height: 16),

          // ====================================================
          // SECURE ACCESS BADGE
          // ====================================================
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.55),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.cyan.shade200),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: Colors.teal.shade700,
                  size: 17,
                ),
                const SizedBox(width: 7),
                Text(
                  'Secure Workshop Access',
                  style: TextStyle(
                    color: Colors.teal.shade800,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // ====================================================
          // FOOTER
          // ====================================================
          Row(
            children: [
              Expanded(
                child: Container(height: 1, color: Colors.blueGrey.shade200),
              ),
              const SizedBox(width: 10),
              Text(
                'WORKSHOP IMS',
                style: TextStyle(
                  color: Colors.blueGrey.shade600,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(height: 1, color: Colors.blueGrey.shade200),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            'Engineering • Inventory • Management',
            style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 10),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // INPUT FIELD
  // ============================================================

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(
        color: Color(0xff073b5c),
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.blueGrey.shade600, fontSize: 13),
        prefixIcon: Icon(icon, color: const Color(0xff00799b)),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white.withOpacity(0.70),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: Colors.cyan.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: Colors.cyan.shade200, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xff008eac), width: 1.5),
        ),
      ),
    );
  }
}

// =================================================================
// ENGINEERING OCEAN PAINTER
// =================================================================

class EngineeringOceanPainter extends CustomPainter {
  final double animationValue;

  EngineeringOceanPainter({required this.animationValue});

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // ============================================================
    // SKY + OCEAN GRADIENT
    // ============================================================

    final backgroundPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xff0379b5),
          Color(0xff075d91),
          Color(0xff064c7a),
          Color(0xff022d55),
          Color(0xff011c39),
        ],
        stops: [0.0, 0.30, 0.53, 0.76, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, width, height));

    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), backgroundPaint);

    // ============================================================
    // HORIZON
    // ============================================================

    final horizonY = height * 0.42;

    final horizonPaint = Paint()
      ..shader = LinearGradient(
        colors: [Colors.white.withOpacity(0.08), Colors.cyan.withOpacity(0.02)],
      ).createShader(Rect.fromLTWH(0, horizonY - 50, width, 100));

    canvas.drawRect(Rect.fromLTWH(0, horizonY - 50, width, 100), horizonPaint);

    // ============================================================
    // ENGINEERING GRID
    // ============================================================

    _drawEngineeringGrid(canvas, size);

    // ============================================================
    // CLOUD / SKY LINES
    // ============================================================

    _drawSkyLines(canvas, size);

    // ============================================================
    // AIRCRAFT - SKY
    // ============================================================

    _drawAircraft(
      canvas,
      Offset(width * 0.78, height * 0.15),
      math.min(width, height) * 0.25,
    );

    // ============================================================
    // SHIP - SEA SURFACE
    // ============================================================

    _drawShip(
      canvas,
      Offset(width * 0.14, horizonY + 18),
      math.min(width, height) * 0.27,
    );

    // ============================================================
    // OCEAN WAVES
    // ============================================================

    _drawWaves(canvas, size);

    // ============================================================
    // UNDERWATER LIGHT
    // ============================================================

    _drawUnderwaterLight(canvas, size);

    // ============================================================
    // SUBMARINE - UNDER WATER
    // ============================================================

    _drawSubmarine(
      canvas,
      Offset(width * 0.77, height * 0.78),
      math.min(width, height) * 0.27,
    );

    // ============================================================
    // BUBBLES
    // ============================================================

    _drawBubbles(canvas, size);

    // ============================================================
    // FISH
    // ============================================================

    _drawFish(canvas, size);

    // ============================================================
    // RADAR
    // ============================================================

    _drawRadar(
      canvas,
      Offset(width * 0.10, height * 0.84),
      math.min(width, height) * 0.12,
    );
  }

  // ============================================================
  // GRID
  // ============================================================

  void _drawEngineeringGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.cyan.withOpacity(0.07)
      ..strokeWidth = 0.7;

    const gridSize = 32.0;

    for (double x = 0; x < size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (double y = 0; y < size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  // ============================================================
  // SKY LINES
  // ============================================================

  void _drawSkyLines(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..strokeWidth = 1;

    for (int i = 0; i < 8; i++) {
      final y = 55.0 + i * 38;

      canvas.drawLine(
        Offset(size.width * 0.02, y),
        Offset(size.width * 0.35, y),
        paint,
      );
    }
  }

  // ============================================================
  // AIRCRAFT
  // ============================================================

  void _drawAircraft(Canvas canvas, Offset center, double scale) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.60)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final path = Path();

    final x = center.dx;
    final y = center.dy;

    // fuselage
    path.moveTo(x - scale * 0.48, y);

    path.quadraticBezierTo(x, y - scale * 0.08, x + scale * 0.48, y);

    path.quadraticBezierTo(x, y + scale * 0.08, x - scale * 0.48, y);

    // main wing
    path.moveTo(x - scale * 0.05, y);

    path.lineTo(x - scale * 0.40, y - scale * 0.28);

    path.lineTo(x - scale * 0.44, y - scale * 0.26);

    path.lineTo(x - scale * 0.13, y);

    // second wing
    path.moveTo(x + scale * 0.05, y);

    path.lineTo(x + scale * 0.40, y + scale * 0.28);

    path.lineTo(x + scale * 0.44, y + scale * 0.26);

    path.lineTo(x + scale * 0.13, y);

    // tail
    path.moveTo(x + scale * 0.32, y);

    path.lineTo(x + scale * 0.44, y - scale * 0.17);

    path.moveTo(x + scale * 0.32, y);

    path.lineTo(x + scale * 0.44, y + scale * 0.17);

    canvas.drawPath(path, paint);

    // blueprint circles
    canvas.drawCircle(
      Offset(x, y),
      scale * 0.62,
      Paint()
        ..color = Colors.cyanAccent.withOpacity(0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  // ============================================================
  // SHIP
  // ============================================================

  void _drawShip(Canvas canvas, Offset center, double scale) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.62)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final x = center.dx;
    final y = center.dy;

    final ship = Path();

    // hull
    ship.moveTo(x - scale * 0.55, y);

    ship.lineTo(x - scale * 0.42, y + scale * 0.13);

    ship.lineTo(x + scale * 0.42, y + scale * 0.13);

    ship.lineTo(x + scale * 0.55, y);

    ship.close();

    canvas.drawPath(ship, paint);

    // deck
    canvas.drawLine(
      Offset(x - scale * 0.40, y),
      Offset(x + scale * 0.38, y),
      paint,
    );

    // bridge
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(x + scale * 0.05, y - scale * 0.10),
        width: scale * 0.25,
        height: scale * 0.20,
      ),
      paint,
    );

    // mast
    canvas.drawLine(
      Offset(x - scale * 0.05, y - scale * 0.10),
      Offset(x - scale * 0.05, y - scale * 0.38),
      paint,
    );

    // radar
    canvas.drawLine(
      Offset(x - scale * 0.05, y - scale * 0.38),
      Offset(x + scale * 0.10, y - scale * 0.42),
      paint,
    );

    // windows
    for (int i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(x - scale * 0.28 + i * scale * 0.10, y + scale * 0.04),
        scale * 0.018,
        paint,
      );
    }
  }

  // ============================================================
  // SUBMARINE
  // ============================================================

  void _drawSubmarine(Canvas canvas, Offset center, double scale) {
    final paint = Paint()
      ..color = Colors.cyanAccent.withOpacity(0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final x = center.dx;
    final y = center.dy;

    // Main body
    final body = Path();

    body.moveTo(x - scale * 0.60, y);

    body.quadraticBezierTo(
      x - scale * 0.42,
      y - scale * 0.18,
      x,
      y - scale * 0.18,
    );

    body.quadraticBezierTo(
      x + scale * 0.46,
      y - scale * 0.18,
      x + scale * 0.60,
      y,
    );

    body.quadraticBezierTo(
      x + scale * 0.46,
      y + scale * 0.18,
      x,
      y + scale * 0.18,
    );

    body.quadraticBezierTo(
      x - scale * 0.46,
      y + scale * 0.18,
      x - scale * 0.60,
      y,
    );

    canvas.drawPath(body, paint);

    // Conning tower
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(x, y - scale * 0.19),
        width: scale * 0.20,
        height: scale * 0.12,
      ),
      paint,
    );

    // Periscope
    canvas.drawLine(
      Offset(x, y - scale * 0.25),
      Offset(x, y - scale * 0.36),
      paint,
    );

    canvas.drawLine(
      Offset(x, y - scale * 0.36),
      Offset(x + scale * 0.07, y - scale * 0.36),
      paint,
    );

    // Propeller shaft
    canvas.drawLine(
      Offset(x + scale * 0.58, y),
      Offset(x + scale * 0.72, y),
      paint,
    );

    // Propeller
    canvas.drawLine(
      Offset(x + scale * 0.72, y - scale * 0.10),
      Offset(x + scale * 0.72, y + scale * 0.10),
      paint,
    );

    canvas.drawLine(
      Offset(x + scale * 0.66, y - scale * 0.07),
      Offset(x + scale * 0.78, y + scale * 0.07),
      paint,
    );

    // Hull lines
    for (int i = -2; i <= 2; i++) {
      canvas.drawLine(
        Offset(x - scale * 0.35, y + i * scale * 0.045),
        Offset(x + scale * 0.35, y + i * scale * 0.045),
        Paint()
          ..color = Colors.cyanAccent.withOpacity(0.15)
          ..strokeWidth = 0.7,
      );
    }
  }

  // ============================================================
  // WAVES
  // ============================================================

  void _drawWaves(Canvas canvas, Size size) {
    final horizon = size.height * 0.42;

    final wavePaint = Paint()
      ..color = Colors.white.withOpacity(0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (int row = 0; row < 10; row++) {
      final path = Path();

      final y = horizon + 20 + row * (size.height * 0.055);

      final offset = math.sin(animationValue * math.pi * 2 + row) * 22;

      path.moveTo(-20, y);

      for (double x = -20; x <= size.width + 30; x += 45) {
        final waveY =
            y +
            math.sin((x / 65) + animationValue * math.pi * 2 + row) *
                (5 + row * 0.6) +
            offset;

        path.lineTo(x, waveY);
      }

      canvas.drawPath(path, wavePaint);
    }
  }

  // ============================================================
  // UNDERWATER LIGHT
  // ============================================================

  void _drawUnderwaterLight(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader =
          RadialGradient(
            colors: [Colors.cyanAccent.withOpacity(0.14), Colors.transparent],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.52, size.height * 0.72),
              radius: size.width * 0.75,
            ),
          );

    canvas.drawCircle(
      Offset(size.width * 0.52, size.height * 0.72),
      size.width * 0.75,
      paint,
    );
  }

  // ============================================================
  // BUBBLES
  // ============================================================

  void _drawBubbles(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int i = 0; i < 28; i++) {
      final baseX = (i * 83.0) % size.width;

      final baseY = size.height * 0.58 + ((i * 71.0) % (size.height * 0.38));

      final movement = math.sin(animationValue * math.pi * 2 + i) * 8;

      final radius = 2.0 + (i % 4) * 1.3;

      canvas.drawCircle(Offset(baseX + movement, baseY), radius, paint);
    }
  }

  // ============================================================
  // FISH
  // ============================================================

  void _drawFish(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.18)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < 12; i++) {
      final x =
          ((i * 110.0) + animationValue * size.width * 0.6) %
              (size.width + 80) -
          40;

      final y = size.height * 0.78 + (i % 4) * 35;

      final path = Path();

      path.moveTo(x, y);

      path.quadraticBezierTo(x + 9, y - 7, x + 18, y);

      path.quadraticBezierTo(x + 9, y + 7, x, y);

      path.moveTo(x, y);

      path.lineTo(x - 8, y - 6);

      path.lineTo(x - 8, y + 6);

      path.close();

      canvas.drawPath(path, paint);
    }
  }

  // ============================================================
  // RADAR
  // ============================================================

  void _drawRadar(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..color = Colors.cyanAccent.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int i = 1; i <= 3; i++) {
      canvas.drawCircle(center, radius * i / 3, paint);
    }

    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      paint,
    );

    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      paint,
    );

    final angle = animationValue * math.pi * 2;

    canvas.drawLine(
      center,
      Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      ),
      Paint()
        ..color = Colors.cyanAccent.withOpacity(0.35)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant EngineeringOceanPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}
