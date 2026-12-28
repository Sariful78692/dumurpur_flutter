import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('সেটিংস'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Card(child: ListTile(leading: const Icon(Icons.settings_outlined, color: emerald), title: const Text('ভাষা, থিম ও অ্যাপের পছন্দ পরিবর্তন করুন'))),
      Card(child: ListTile(leading: const Icon(Icons.mosque, color: gold), title: Text(appLanguage == Language.english ? 'Dumurpur Chistiya Nizamiya Darbar Sharif' : 'ডুমুরপুর চিশতীয়া নিজামিয়া দরবার শরীফ'))),
      const SizedBox(height: 20),
      Text('App Developer', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: deepGreen)),
      Card(child: ListTile(leading: const Icon(Icons.person_outline, color: gold), title: const Text('Sariful Basiri Chisti'), trailing: const Text('8967985786'), onTap: () => launchUrl(Uri(scheme: 'tel', path: '8967985786')))),
    ]),
  );
}

class ThemeSettingsScreen extends StatelessWidget {
  const ThemeSettingsScreen({required this.themeMode, required this.onThemeModeChanged, required this.language, required this.onLanguageChanged, super.key});
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Language language;
  final ValueChanged<Language> onLanguageChanged;
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('সেটিংস'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      RadioListTile(value: ThemeMode.system, groupValue: themeMode, onChanged: (v) => onThemeModeChanged(v!), title: const Text('সিস্টেম সেটিংস')),
      RadioListTile(value: ThemeMode.light, groupValue: themeMode, onChanged: (v) => onThemeModeChanged(v!), title: const Text('লাইট মোড')),
      RadioListTile(value: ThemeMode.dark, groupValue: themeMode, onChanged: (v) => onThemeModeChanged(v!), title: const Text('ডার্ক মোড')),
      const Divider(),
      RadioListTile(value: Language.bengali, groupValue: language, onChanged: (v) => onLanguageChanged(v!), title: const Text('বাংলা')),
      RadioListTile(value: Language.english, groupValue: language, onChanged: (v) => onLanguageChanged(v!), title: const Text('English')),
    ]),
  );
}
