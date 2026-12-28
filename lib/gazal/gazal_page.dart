import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../main.dart';

class GazalScreen extends StatefulWidget {
  const GazalScreen({super.key});
  @override State<GazalScreen> createState() => _GazalPageState();
}

class _GazalPageState extends State<GazalScreen> {
  List<Map<String, dynamic>> gazals = [];
  int index = 0;
  bool loading = true;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('gazals').get();
      gazals = snap.docs.map((d) => <String, dynamic>{'id': d.id, ...d.data()}).toList();
      gazals.sort((a, b) => (int.tryParse(a['order'].toString()) ?? 999).compareTo(int.tryParse(b['order'].toString()) ?? 999));
    } finally { if (mounted) setState(() => loading = false); }
  }

  @override Widget build(BuildContext context) {
    final item = gazals.isEmpty ? <String, dynamic>{} : gazals[index];
    final title = (item['title'] ?? item['name'] ?? 'গজল').toString();
    final lyrics = (item['lyrics'] ?? item['description'] ?? item['content'] ?? '').toString();
    return Scaffold(
      appBar: AppBar(title: Text(appLanguage == Language.english ? 'Ghazal Book' : 'গজল বুক'), leading: const BackButton()),
      body: loading ? const Center(child: CircularProgressIndicator(color: gold)) : gazals.isEmpty ? const Center(child: Text('কোনো গজল পাওয়া যায়নি')) : ListView(padding: const EdgeInsets.all(20), children: [
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: deepGreen, fontSize: 21, fontWeight: FontWeight.w800)), const Divider(height: 28), Text(lyrics, style: const TextStyle(fontSize: 17, height: 1.7))]))),
        const SizedBox(height: 20), Row(children: [Expanded(child: OutlinedButton.icon(onPressed: index > 0 ? () => setState(() => index--) : null, icon: const Icon(Icons.arrow_back), label: const Text('আগের গজল'))), const SizedBox(width: 12), Expanded(child: ElevatedButton.icon(onPressed: index < gazals.length - 1 ? () => setState(() => index++) : null, icon: const Icon(Icons.arrow_forward), label: const Text('পরের গজল')))]),
      ]),
    );
  }
}
