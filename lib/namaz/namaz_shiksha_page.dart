import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../main.dart';

class NamazShikshaScreen extends StatefulWidget {
  const NamazShikshaScreen({super.key});
  @override State<NamazShikshaScreen> createState() => _NamazShikshaPageState();
}

class _NamazShikshaPageState extends State<NamazShikshaScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? selected;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    for (final name in const ['namaz_shiksha', 'namazShiksha']) {
      try {
        final snap = await FirebaseFirestore.instance.collection(name).get();
        if (snap.docs.isNotEmpty) { if (mounted) setState(() { items = snap.docs.map((d) => <String, dynamic>{'id': d.id, ...d.data()}).toList(); loading = false; }); return; }
      } catch (_) {}
    }
    if (mounted) setState(() => loading = false);
  }

  String _title(Map<String, dynamic> item) => (item['title'] ?? item['name'] ?? item['label'] ?? 'নামাজ শিক্ষা').toString();
  String _content(Map<String, dynamic> item) => (item['description'] ?? item['content'] ?? item['bani'] ?? item['bio'] ?? '').toString();

  @override Widget build(BuildContext context) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      groups.putIfAbsent(_title(item), () => <Map<String, dynamic>>[]).add(item);
    }
    return Scaffold(
      appBar: AppBar(title: Text(appLanguage == Language.english ? 'Namaz Shiksha' : 'নামাজ শিক্ষা'), leading: const BackButton()),
      body: loading ? const Center(child: CircularProgressIndicator(color: gold)) : selected == null
          ? ListView(padding: const EdgeInsets.all(20), children: [for (final title in groups.keys) Card(child: ListTile(leading: const Icon(Icons.self_improvement, color: gold), title: Text(title), trailing: const Icon(Icons.chevron_right), onTap: () => setState(() => selected = title)))])
          : ListView(padding: const EdgeInsets.all(20), children: [TextButton.icon(onPressed: () => setState(() => selected = null), icon: const Icon(Icons.arrow_back), label: const Text('সব শিরোনাম')), Text(selected!, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: deepGreen)), const SizedBox(height: 12), for (final item in groups[selected!]!) Card(child: Padding(padding: const EdgeInsets.all(18), child: Text(_content(item), textAlign: TextAlign.justify, style: const TextStyle(fontSize: 16, height: 1.6))))]),
    );
  }
}
