import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const LearneraApp());

const olive = Color(0xFF4A5D23);
const oliveLight = Color(0xFF8FA65A);
const bg = Color(0xFFF4F6EE);

class LearneraApp extends StatelessWidget {
  const LearneraApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Learnera',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: olive, surface: Colors.white),
          scaffoldBackgroundColor: bg,
        ),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const lockChannel = MethodChannel('learnera/lock');
  int tab = 0;
  bool bn = false;
  double targetMin = 300, studiedMin = 60;
  List<Map<String, dynamic>> courses = [
    {'name': 'CSE 201', 'target': 120.0, 'done': 60.0},
    {'name': 'MGT 281', 'target': 120.0, 'done': 30.0},
    {'name': 'ENG 105', 'target': 90.0, 'done': 45.0},
  ];
  List<Map<String, dynamic>> plans = [
    {'title': 'CSE 201 - Chapter 3', 'when': 'Today 8:00 PM'},
    {'title': 'MGT 281 - Lecture 2 revision', 'when': 'Tomorrow 7:00 PM'},
  ];
  List<Map<String, dynamic>> reminders = [
    {'title': 'English Presentation', 'cat': 'Presentation', 'days': 3, 'done': false},
    {'title': 'MGT 281 Exam', 'cat': 'Exam', 'days': 7, 'done': false},
  ];
  List<Map<String, dynamic>> lockApps = [
    {'name': 'Facebook', 'pkg': 'com.facebook.katana', 'on': true},
    {'name': 'Instagram', 'pkg': 'com.instagram.android', 'on': true},
    {'name': 'TikTok', 'pkg': 'com.zhiliaoapp.musically', 'on': true},
    {'name': 'YouTube', 'pkg': 'com.google.android.youtube', 'on': false},
    {'name': 'PUBG Mobile', 'pkg': 'com.tencent.ig', 'on': false},
  ];
  bool locking = false;
  int lockMins = 60;
  DateTime? lockUntil;
  Timer? _timer;

  String t(String en, String bnText) => bn ? bnText : en;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (locking && lockUntil != null && DateTime.now().isAfter(lockUntil!)) {
        setState(() => locking = false);
        _syncLock();
      }
    });
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('state');
    if (s != null) {
      final d = jsonDecode(s) as Map<String, dynamic>;
      setState(() {
        bn = d['bn'] ?? false;
        targetMin = (d['target'] ?? 300).toDouble();
        studiedMin = (d['studied'] ?? 60).toDouble();
        courses = List<Map<String, dynamic>>.from((d['courses'] ?? courses).map((e) => Map<String, dynamic>.from(e)));
        plans = List<Map<String, dynamic>>.from((d['plans'] ?? plans).map((e) => Map<String, dynamic>.from(e)));
        reminders = List<Map<String, dynamic>>.from((d['reminders'] ?? reminders).map((e) => Map<String, dynamic>.from(e)));
        lockApps = List<Map<String, dynamic>>.from((d['lockApps'] ?? lockApps).map((e) => Map<String, dynamic>.from(e)));
      });
    }
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('state', jsonEncode({
      'bn': bn, 'target': targetMin, 'studied': studiedMin,
      'courses': courses, 'plans': plans, 'reminders': reminders, 'lockApps': lockApps,
    }));
  }

  Future<void> _syncLock() async {
    try {
      final pkgs = lockApps.where((a) => a['on'] == true).map((a) => a['pkg'] as String).toList();
      await lockChannel.invokeMethod('setLock', {
        'packages': pkgs,
        'until': locking && lockUntil != null ? lockUntil!.millisecondsSinceEpoch : 0,
      });
    } catch (_) {}
  }

  String fmt(double min) {
    final h = min ~/ 60, m = (min % 60).round();
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  Future<void> _addDialog(String title, List<String> fields, void Function(List<String>) onAdd) async {
    final ctrls = fields.map((_) => TextEditingController()).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < fields.length; i++)
            TextField(controller: ctrls[i], decoration: InputDecoration(labelText: fields[i])),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel', 'বাতিল'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Add', 'যোগ করুন'))),
        ],
      ),
    );
    if (ok == true) { onAdd(ctrls.map((c) => c.text.trim()).toList()); _save(); }
  }

  Widget card(Widget child) => Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      );

  Widget todayPage() {
    final pct = (studiedMin / targetMin).clamp(0.0, 1.0);
    final exam = reminders.where((r) => r['cat'] == 'Exam').firstOrNull;
    return ListView(padding: const EdgeInsets.all(16), children: [
      card(Column(children: [
        Text(t('Daily target', 'দৈনিক লক্ষ্য'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 12),
        SizedBox(width: 160, height: 160, child: Stack(alignment: Alignment.center, children: [
          SizedBox.expand(child: CircularProgressIndicator(value: pct, strokeWidth: 14, color: olive, backgroundColor: oliveLight.withOpacity(.25))),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text(fmt(studiedMin), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: olive)),
            Text('${t('of', '/')} ${fmt(targetMin)}'),
            Text('${fmt((targetMin - studiedMin).clamp(0, 9999))} ${t('left', 'বাকি')}', style: const TextStyle(color: oliveLight, fontWeight: FontWeight.bold)),
          ]),
        ])),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          for (final m in [15, 30, 60])
            FilledButton.tonal(onPressed: () { setState(() => studiedMin += m); _save(); }, child: Text('+$m min')),
          OutlinedButton(
            onPressed: () => _addDialog(t('Set exact target (minutes)', 'লক্ষ্য (মিনিট)'), ['Minutes'], (v) {
              final n = double.tryParse(v[0]);
              if (n != null && n >= 15) setState(() => targetMin = n);
            }),
            child: Text(t('Set target', 'লক্ষ্য ঠিক করুন')),
          ),
        ]),
      ])),
      const SizedBox(height: 12),
      if (exam != null)
        card(ListTile(
          leading: const Icon(Icons.event, color: olive, size: 32),
          title: Text('${exam['title']}'),
          subtitle: Text('${exam['days']} ${t('days left', 'দিন বাকি')}'),
        )),
      const SizedBox(height: 12),
      card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t("Today's routine", 'আজকের রুটিন'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        for (final p in plans) ListTile(leading: const Icon(Icons.menu_book, color: olive), title: Text(p['title']), subtitle: Text(p['when'])),
      ])),
    ]);
  }

  Widget planPage() => ListView(padding: const EdgeInsets.all(16), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(t('My courses', 'আমার কোর্স'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          FilledButton.icon(
            onPressed: () => _addDialog(t('Add course', 'কোর্স যোগ করুন'), [t('Course name', 'কোর্সের নাম'), t('Target minutes', 'লক্ষ্য মিনিট')], (v) {
              if (v[0].isNotEmpty) setState(() => courses.add({'name': v[0], 'target': double.tryParse(v[1]) ?? 120.0, 'done': 0.0}));
            }),
            icon: const Icon(Icons.add), label: Text(t('Add course', 'কোর্স যোগ')),
          ),
        ]),
        const SizedBox(height: 8),
        for (var i = 0; i < courses.length; i++)
          card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(courses[i]['name'], style: const TextStyle(fontWeight: FontWeight.bold))),
              Text('${(((courses[i]['done'] as num) / (courses[i]['target'] as num)) * 100).clamp(0, 100).round()}%'),
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () { setState(() => courses.removeAt(i)); _save(); }),
            ]),
            LinearProgressIndicator(value: ((courses[i]['done'] as num) / (courses[i]['target'] as num)).clamp(0.0, 1.0).toDouble(), color: olive, backgroundColor: oliveLight.withOpacity(.25)),
            const SizedBox(height: 6),
            Text('${fmt((courses[i]['done'] as num).toDouble())} / ${fmt((courses[i]['target'] as num).toDouble())}'),
            Wrap(spacing: 8, children: [
              for (final m in [15, 30, 60])
                TextButton(onPressed: () { setState(() { courses[i]['done'] = (courses[i]['done'] as num) + m; studiedMin += m; }); _save(); }, child: Text('+$m min')),
            ]),
          ])),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(t('Study plan', 'পড়ার পরিকল্পনা'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          FilledButton.icon(
            onPressed: () => _addDialog(t('Add plan', 'পরিকল্পনা যোগ'), [t('Chapter / topic', 'অধ্যায়'), t('When', 'কখন')], (v) {
              if (v[0].isNotEmpty) setState(() => plans.add({'title': v[0], 'when': v[1]}));
            }),
            icon: const Icon(Icons.add), label: Text(t('Add plan', 'যোগ করুন')),
          ),
        ]),
        for (var i = 0; i < plans.length; i++)
          card(ListTile(
            leading: const Icon(Icons.schedule, color: olive),
            title: Text(plans[i]['title']), subtitle: Text(plans[i]['when']),
            trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () { setState(() => plans.removeAt(i)); _save(); }),
          )),
      ]);

  Widget reminderPage() => ListView(padding: const EdgeInsets.all(16), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(t('Exams & reminders', 'পরীক্ষা ও রিমাইন্ডার'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          FilledButton.icon(
            onPressed: () => _addDialog(t('Add reminder', 'রিমাইন্ডার যোগ'), [t('Title', 'শিরোনাম'), t('Category (Exam/Presentation/Assignment/Other)', 'ধরন'), t('Days from now', 'কত দিন পর')], (v) {
              if (v[0].isNotEmpty) setState(() => reminders.add({'title': v[0], 'cat': v[1].isEmpty ? 'Other' : v[1], 'days': int.tryParse(v[2]) ?? 3, 'done': false}));
            }),
            icon: const Icon(Icons.add), label: Text(t('Add', 'যোগ')),
          ),
        ]),
        const SizedBox(height: 8),
        for (var i = 0; i < reminders.length; i++)
          card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(reminders[i]['cat'] == 'Exam' ? Icons.event : Icons.notifications, color: olive),
              title: Text(reminders[i]['title'], style: TextStyle(decoration: reminders[i]['done'] == true ? TextDecoration.lineThrough : null)),
              subtitle: Text('${reminders[i]['cat']} • ${reminders[i]['days']} ${t('days left', 'দিন বাকি')}'),
              trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () { setState(() => reminders.removeAt(i)); _save(); }),
            ),
            if ((reminders[i]['days'] as int) <= 3 && reminders[i]['done'] != true) ...[
              Text(t('Daily check-in: is it complete?', 'প্রতিদিনের খোঁজ: শেষ হয়েছে?')),
              Row(children: [
                FilledButton(onPressed: () { setState(() => reminders[i]['done'] = true); _save(); }, child: Text(t('Complete', 'শেষ হয়েছে'))),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () {}, child: Text(t('Not yet', 'এখনো না'))),
              ]),
            ],
          ])),
      ]);

  Widget lockPage() => ListView(padding: const EdgeInsets.all(16), children: [
        card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('App lock', 'অ্যাপ লক'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 6),
          Text(t('Lock distracting apps for a timer. Needs Usage Access + Display over other apps permission.',
              'টাইমার দিয়ে অ্যাপ লক করুন। Usage Access + overlay অনুমতি লাগবে।')),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: () => lockChannel.invokeMethod('openUsageSettings'), child: Text(t('Usage Access', 'Usage Access'))),
            OutlinedButton(onPressed: () => lockChannel.invokeMethod('openOverlaySettings'), child: Text(t('Overlay permission', 'Overlay অনুমতি'))),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (final m in [30, 60, 120, 180])
              ChoiceChip(label: Text('$m min'), selected: lockMins == m, onSelected: (_) => setState(() => lockMins = m)),
          ]),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: olive, padding: const EdgeInsets.all(14)),
            onPressed: () {
              setState(() {
                locking = !locking;
                lockUntil = locking ? DateTime.now().add(Duration(minutes: lockMins)) : null;
              });
              _syncLock();
            },
            icon: Icon(locking ? Icons.lock_open : Icons.lock),
            label: Text(locking ? t('Unlock now', 'আনলক করুন') : t('Start lock', 'লক শুরু করুন')),
          )),
          if (locking && lockUntil != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('${t('Locked until', 'লক থাকবে')} ${TimeOfDay.fromDateTime(lockUntil!).format(context)}')),
        ])),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(t('Apps to lock', 'লক করার অ্যাপ'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          TextButton.icon(
            onPressed: () => _addDialog(t('Add app', 'অ্যাপ যোগ'), [t('App name', 'অ্যাপের নাম'), t('Package name', 'প্যাকেজ নাম')], (v) {
              if (v[0].isNotEmpty) setState(() => lockApps.add({'name': v[0], 'pkg': v[1], 'on': true}));
            }),
            icon: const Icon(Icons.add), label: Text(t('Add app', 'অ্যাপ যোগ')),
          ),
        ]),
        for (var i = 0; i < lockApps.length; i++)
          card(SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(lockApps[i]['name']),
            subtitle: Text(lockApps[i]['pkg']),
            value: lockApps[i]['on'] == true,
            activeColor: olive,
            onChanged: (v) { setState(() => lockApps[i]['on'] = v); _save(); _syncLock(); },
            secondary: IconButton(icon: const Icon(Icons.close), onPressed: () { setState(() => lockApps.removeAt(i)); _save(); _syncLock(); }),
          )),
      ]);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final pages = [todayPage(), planPage(), reminderPage(), lockPage()];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Learnera', style: TextStyle(fontWeight: FontWeight.bold, color: olive)),
          Text('${now.day}/${now.month}/${now.year}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ]),
        actions: [
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('EN')), ButtonSegment(value: true, label: Text('BN'))],
            selected: {bn},
            onSelectionChanged: (s) { setState(() => bn = s.first); _save(); },
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(tab), child: pages[tab])),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.today), label: t('Today', 'আজ')),
          NavigationDestination(icon: const Icon(Icons.menu_book), label: t('Plan', 'পরিকল্পনা')),
          NavigationDestination(icon: const Icon(Icons.notifications), label: t('Reminder', 'রিমাইন্ডার')),
          NavigationDestination(icon: const Icon(Icons.lock), label: t('Lock', 'লক')),
        ],
      ),
    );
  }
}
