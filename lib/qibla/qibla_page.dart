import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import '../main.dart';

class QiblaFinderScreen extends StatelessWidget {
  const QiblaFinderScreen({super.key});
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Qibla Finder' : 'কিবলা ফাইন্ডার'), leading: const BackButton()),
    body: StreamBuilder<CompassEvent>(stream: FlutterCompass.events, builder: (context, snapshot) {
      final heading = snapshot.data?.heading ?? 0;
      final angle = (360 - heading) * math.pi / 180;
      return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Transform.rotate(angle: angle, child: const Icon(Icons.navigation, size: 220, color: emerald)),
        const SizedBox(height: 24),
        const Text('270° West', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8), const Text('Turn your phone until the arrow points forward.'),
      ]));
    }),
  );
}
