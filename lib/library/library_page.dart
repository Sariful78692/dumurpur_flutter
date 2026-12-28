import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});
  static const books = [
    ('সুন্নি পরিচয় - মাওলানা বসির আল হাসান চিশতী', 'assets/pdfs/SunniPorichoy.pdf'),
    ('মুরীদের করণীয় - ডুমুরপুর দরবার শরীফ', 'assets/pdfs/MuriderKoroniyo.pdf'),
  ];
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Library' : 'লাইব্রেরি'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('অফলাইন বই', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      for (final book in books) Card(child: ListTile(leading: const Icon(Icons.picture_as_pdf, color: gold), title: Text(book.$1), subtitle: const Text('ইন্টারনেট ছাড়াই পড়ুন'), trailing: const Icon(Icons.menu_book, color: emerald), onTap: () { if (kIsWeb) { launchUrl(Uri.base.resolve(book.$2), webOnlyWindowName: '_blank'); } else { Navigator.push(context, MaterialPageRoute(builder: (_) => PdfReaderScreen(title: book.$1, assetPath: book.$2))); } })),
    ]),
  );
}

class PdfReaderScreen extends StatelessWidget {
  const PdfReaderScreen({required this.title, required this.assetPath, super.key});
  final String title;
  final String assetPath;
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(title), leading: const BackButton()), body: SfPdfViewer.asset(assetPath));
}
