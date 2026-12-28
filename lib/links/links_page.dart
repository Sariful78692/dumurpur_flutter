import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';

class ExternalLinksScreen extends StatelessWidget {
  const ExternalLinksScreen({super.key});
  static const links = [
    ('Location', 'দরবার শরীফের অবস্থান দেখুন', Icons.location_on_outlined, 'https://maps.app.goo.gl/m7EBbzA2Rwksh6oA7?g_st=ac'),
    ('YouTube', 'অফিসিয়াল YouTube চ্যানেল', Icons.play_circle_outline, 'https://www.youtube.com/@DUMURPURCHISTIYADARBARSHARIF'),
    ('Facebook', 'অফিসিয়াল Facebook group', Icons.facebook, 'https://www.facebook.com/groups/1304852206304267'),
    ('WhatsApp', 'দরবারের WhatsApp group', Icons.chat, 'https://chat.whatsapp.com/IDy4rB5lj7RCnZDEMQqUDa'),
  ];
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Contact & Links' : 'যোগাযোগ ও লিংক'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('দরবারের সঙ্গে যুক্ত থাকুন', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 14),
      for (final link in links) Card(child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: CircleAvatar(backgroundColor: const Color(0x1A075B43), child: Icon(link.$3, color: emerald)),
        title: Text(link.$1, style: const TextStyle(fontWeight: FontWeight.w800, color: deepGreen)),
        subtitle: Text(link.$2), trailing: const Icon(Icons.open_in_new, color: emerald),
        onTap: () async { if (!await launchUrl(Uri.parse(link.$4), mode: LaunchMode.externalApplication) && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('লিংকটি খোলা যায়নি'))); },
      )),
    ]),
  );
}
