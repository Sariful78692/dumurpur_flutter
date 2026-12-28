import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';

class DonationScreen extends StatelessWidget {
  const DonationScreen({super.key});
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Donation' : 'দান'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: emerald, borderRadius: BorderRadius.circular(22)), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.volunteer_activism, color: gold, size: 42), SizedBox(height: 14), Text('দরবার শরীফের জন্য দান', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)), SizedBox(height: 8), Text('আপনার সহযোগিতা দরবার শরীফের সেবা ও দ্বীনি কার্যক্রমে সহায়তা করে।', style: TextStyle(color: Colors.white70, height: 1.5))])),
      const SizedBox(height: 18),
      Card(color: Colors.white, child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
        const Text('Donate via', style: TextStyle(color: Color(0xFF4B1D7A), fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('PhonePe', style: TextStyle(color: Color(0xFF5F259F), fontSize: 29, fontWeight: FontWeight.w900)),
        Image.asset('assets/images/donation_qr.png', width: 190, height: 190, fit: BoxFit.contain),
        const Text('PhonePe Number', style: TextStyle(color: Color(0xFF5F259F), fontWeight: FontWeight.w700)),
        GestureDetector(onTap: () => launchUrl(Uri(scheme: 'tel', path: '6296429997')), child: const Text('6296429997', style: TextStyle(color: Color(0xFF2E0F4F), fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 1.5))),
        const SizedBox(height: 6), const Text('SEKH BASIR HOSSAIN SARKAR', style: TextStyle(color: deepGreen, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8), const Text('Use this number in your PhonePe app to make a donation.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 12)),
      ]))),
    ]),
  );
}
