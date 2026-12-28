import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';

class DynamicLinksScreen extends StatelessWidget {
  const DynamicLinksScreen({super.key});

  static const fallback = [
    ('Location', 'Darbar Sharif location', Icons.location_on_outlined, 'https://maps.app.goo.gl/m7EBbzA2Rwksh6oA7?g_st=ac'),
    ('YouTube', 'Official YouTube channel', Icons.play_circle_outline, 'https://www.youtube.com/@DUMURPURCHISTIYADARBARSHARIF'),
    ('Facebook', 'Official Facebook group', Icons.facebook, 'https://www.facebook.com/groups/1304852206304267'),
    ('WhatsApp', 'Darbar WhatsApp group', Icons.chat, 'https://chat.whatsapp.com/IDy4rB5lj7RCnZDEMQqUDa'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(appLanguage == Language.english ? 'Contact & Links' : 'যোগাযোগ ও লিংক'), leading: const BackButton()),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('links').orderBy('order').snapshots(),
        builder: (context, snapshot) {
          final dbLinks = snapshot.data?.docs.map((doc) {
            final data = doc.data();
            return (title: (data['title'] ?? doc.id).toString(), description: (data['description'] ?? '').toString(), url: (data['url'] ?? data['link'] ?? '').toString(), icon: _icon(data['icon']));
          }).where((link) => link.url.isNotEmpty).toList() ?? [];
          final items = dbLinks.isNotEmpty ? dbLinks : fallback.map((x) => (title: x.$1, description: x.$2, url: x.$4, icon: x.$3)).toList();
          return ListView(padding: const EdgeInsets.all(20), children: [
            Text(appLanguage == Language.english ? 'Stay connected with Darbar' : 'দরবারের সঙ্গে যুক্ত থাকুন', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 14),
            for (final link in items) Card(child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), leading: CircleAvatar(backgroundColor: _brandColor(link.title), child: Icon(link.icon, color: Colors.white)), title: Text(link.title, style: const TextStyle(fontWeight: FontWeight.w800, color: deepGreen)), subtitle: Text(link.description), trailing: Icon(Icons.open_in_new, color: _brandColor(link.title)), onTap: () => _open(context, link.url))),
          ]);
        },
      ),
    );
  }

  static IconData _icon(dynamic value) => switch (value?.toString().toLowerCase()) { 'youtube' => Icons.play_circle_outline, 'facebook' => Icons.facebook, 'whatsapp' => Icons.chat, 'location' => Icons.location_on_outlined, _ => Icons.link };
  static Color _brandColor(String title) { final value = title.toLowerCase(); if (value.contains('youtube')) return const Color(0xFFFF0000); if (value.contains('facebook')) return const Color(0xFF1877F2); if (value.contains('whatsapp')) return const Color(0xFF25D366); if (value.contains('location')) return const Color(0xFF4285F4); return emerald; }

  static Future<void> _open(BuildContext context, String value) async {
    final ok = await launchUrl(Uri.parse(value), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('লিংকটি খোলা যায়নি')));
  }
}
