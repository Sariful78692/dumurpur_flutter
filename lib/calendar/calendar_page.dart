import 'package:flutter/material.dart';
import '../main.dart';

class CalendarScreen extends StatelessWidget {
  const CalendarScreen({required this.initialTab, super.key});
  final int initialTab;
  @override Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DefaultTabController(
    length: 2, initialIndex: initialTab,
    child: Scaffold(
      appBar: AppBar(title: Text(appLanguage == Language.english ? 'Calendar' : 'ক্যালেন্ডার'), leading: const BackButton(), bottom: TabBar(
        labelColor: dark ? gold : emerald,
        unselectedLabelColor: dark ? Colors.white60 : Colors.black54,
        indicatorColor: dark ? gold : emerald,
        tabs: const [Tab(text: 'বাংলা'), Tab(text: 'ইসলামিক')],
      )),
      body: const TabBarView(children: [BengaliCalendarView(), IslamicCalendarView()]),
    ),
  );
  }
}

class BengaliCalendarView extends StatelessWidget {
  const BengaliCalendarView({super.key});
  @override Widget build(BuildContext context) {
    final now = DateTime.now();
    final year = now.year - (now.month < 4 || (now.month == 4 && now.day < 14) ? 594 : 593);
    const months = ['বৈশাখ','জ্যৈষ্ঠ','আষাঢ়','শ্রাবণ','ভাদ্র','আশ্বিন','কার্তিক','অগ্রহায়ণ','পৌষ','মাঘ','ফাল্গুন','চৈত্র'];
    var month = (now.month - 4 + 12) % 12;
    final day = now.day >= 18 ? now.day - 17 : now.day + 13;
    if (now.day < 18) month = (month + 11) % 12;
    return _CalendarGrid(title: '${months[month]} $year', selectedDay: day, initialDate: now);
  }
}

class IslamicCalendarView extends StatelessWidget {
  const IslamicCalendarView({super.key});
  @override Widget build(BuildContext context) => _CalendarGrid(title: 'ইসলামিক ক্যালেন্ডার', selectedDay: DateTime.now().day, initialDate: DateTime.now());
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({required this.title, required this.selectedDay, required this.initialDate});
  final String title; final int selectedDay; final DateTime initialDate;
  @override Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final first = DateTime(initialDate.year, initialDate.month, 1).weekday % 7;
    final days = DateTime(initialDate.year, initialDate.month + 1, 0).day;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        const Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [Text('রবি'),Text('সোম'),Text('মঙ্গল'),Text('বুধ'),Text('বৃহস্পতি'),Text('শুক্র'),Text('শনি')]),
        const SizedBox(height: 10),
        GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: first + days, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7), itemBuilder: (_, i) { if (i < first) return const SizedBox(); final day = i - first + 1; final selected = day == selectedDay; return Center(child: CircleAvatar(backgroundColor: selected ? (dark ? Colors.white : emerald) : null, child: Text('$day', style: TextStyle(color: selected ? (dark ? deepGreen : Colors.white) : null, fontWeight: selected ? FontWeight.w800 : null)))); }),
      ]))),
    ]);
  }
}
