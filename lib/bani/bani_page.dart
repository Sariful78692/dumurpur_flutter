import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart';
import '../screens/app_screens.dart' show VoiceButton, cleanDisplayName;

class BaniPage extends StatefulWidget {
  const BaniPage({super.key});
  @override State<BaniPage> createState() => _BaniPageState();
}

class _BaniPageState extends State<BaniPage> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String query = '';
  double fontSize = 16;
  String? expandedAuthor;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('quotes_cache');
      if (cached != null) {
        items = (jsonDecode(cached) as List).map((e) => Map<String, dynamic>.from(e)).toList();
      }
      final snap = await FirebaseFirestore.instance.collection('quotes').get();
      final fresh = snap.docs.map((d) => <String, dynamic>{'id': d.id, ...d.data()}).toList();
      fresh.sort((a, b) => (int.tryParse(a['order'].toString()) ?? 999).compareTo(int.tryParse(b['order'].toString()) ?? 999));
      if (mounted) setState(() => items = fresh);
      await prefs.setString('quotes_cache', jsonEncode(fresh));
    } catch (_) {} finally { if (mounted) setState(() => loading = false); }
  }

  @override Widget build(BuildContext context) {
    final visible = items.where((item) => query.isEmpty || item.values.join(' ').toLowerCase().contains(query)).toList();
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final item in visible) {
      final author = cleanDisplayName(item['authorName']).isNotEmpty ? cleanDisplayName(item['authorName']) : 'অজানা লেখক';
      groups.putIfAbsent(author, () => []).add(item);
    }
    return Scaffold(
      appBar: AppBar(title: Text(appLanguage == Language.english ? 'Words of the Pious' : 'বুজুর্গদের বাণী'), leading: const BackButton()),
      body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(onChanged: (v) => setState(() => query = v.toLowerCase()), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'বাণী খুঁজুন')),
        const SizedBox(height: 16),
        if (loading) const Center(child: CircularProgressIndicator(color: gold)),
        if (!loading && visible.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('কোনো বাণী পাওয়া যায়নি'))),
        for (final group in groups.entries) _BaniAuthorGroup(author: group.key, items: group.value, fontSize: fontSize, expanded: expandedAuthor == group.key, onToggle: () => setState(() => expandedAuthor = expandedAuthor == group.key ? null : group.key)),
      ])),
      floatingActionButton: Row(mainAxisSize: MainAxisSize.min, children: [
        FloatingActionButton.small(heroTag: 'bani-minus', onPressed: () => setState(() => fontSize = fontSize <= 12 ? 12 : fontSize - 1), child: const Icon(Icons.remove)),
        const SizedBox(width: 8),
        FloatingActionButton.small(heroTag: 'bani-plus', onPressed: () => setState(() => fontSize = fontSize >= 24 ? 24 : fontSize + 1), child: const Icon(Icons.add)),
      ]),
    );
  }
}

class _BaniAuthorGroup extends StatelessWidget {
  const _BaniAuthorGroup({required this.author, required this.items, required this.fontSize, required this.expanded, required this.onToggle});
  final String author;
  final List<Map<String, dynamic>> items;
  final double fontSize;
  final bool expanded;
  final VoidCallback onToggle;

  @override Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: InkWell(borderRadius: BorderRadius.circular(20), onTap: onToggle, child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Icon(Icons.person_outline, color: gold), const SizedBox(width: 10), Expanded(child: Text(cleanDisplayName(author), style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : deepGreen, fontWeight: FontWeight.w800, fontSize: 17))), VoiceButton(text: '$author ${items.map((e) => e['title'] ?? e['bani'] ?? e['description'] ?? '').join('. ')}'), Icon(expanded ? Icons.expand_less : Icons.expand_more, color: emerald)]),
      if (expanded) ...items.map((item) => Padding(padding: const EdgeInsets.only(top: 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(item['title']?.toString() ?? 'বাণী', style: const TextStyle(color: emerald, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6), VoiceButton(text: '${item['title'] ?? ''}. ${item['bani'] ?? item['description'] ?? ''}'), const SizedBox(height: 6),
        Text(item['bani']?.toString() ?? item['description']?.toString() ?? '', textAlign: TextAlign.justify, style: TextStyle(fontSize: fontSize, height: 1.6)),
      ]))),
    ]))),
  );
}
