import 'package:flutter_test/flutter_test.dart';
import '../lib/agri_notifications.dart';

const day = '2026-11-27';

Map<String, dynamic> readings(num humidity, num rain, {String date = day}) =>
    {'current': {'time': '${date}T10:00', 'relative_humidity_2m': humidity, 'precipitation': rain}};

List<AgriNotice> alerts({
  Map<String, dynamic>? weather,
  bool sameDistrict = true,
  List<Map<String, dynamic>> tasks = const [],
  List<Map<String, dynamic>> records = const [],
  bool guidanceLoaded = false,
  String en = 'Inspect crops regularly.',
  String si = 'බෝග පරීක්ෂා කරන්න.',
  String today = day,
}) => buildFarmNotices(
  today: today, district: 'Colombo', weather: weather,
  currentDistrictWeather: sameDistrict, tasks: tasks, records: records,
  guidanceLoaded: guidanceLoaded, guidanceEn: en, guidanceSi: si,
);

Map<String, dynamic> task(String title, String date, {bool done = false}) =>
    {'title': title, 'date': date, 'done': done};
Map<String, dynamic> record(String label, {String note = '', bool demo = false}) =>
    {'crop': 'Tomato', 'label': label, 'date': day, 'note': note, 'demo': demo};

void main() {
  test('weather uses real data, current district and day; threshold matches weather page', () {
    expect(alerts(weather: readings(80, 0)).single.kind, AgriNoticeKind.weather);
    expect(alerts(weather: readings(65, 0.1)).single.kind, AgriNoticeKind.weather);
    expect(alerts(weather: readings(79, 0)), isEmpty);
    expect(alerts(weather: readings(99, 1), sameDistrict: false), isEmpty);
    expect(alerts(weather: readings(99, 1, date: '2026-11-26')), isEmpty);
    expect(alerts(weather: readings(999, 1)), isEmpty);
    expect(alerts(), isEmpty);
  });

  test('only due or overdue incomplete tasks; deduplicate exact matches', () {
    final entries = alerts(tasks: [
      task('Inspect crop', day),
      task('Inspect crop', day),
      task('Check plants', '2026-11-26'),
      task('Future activity', '2026-11-28'),
      task('Completed', day, done: true),
      task('Invalid', '2026-11-31'),
    ]);
    expect(entries.length, 2);
    expect(entries[0].titleEn, 'Farm activity today');
    expect(entries[1].titleEn, 'Overdue farm activity');
    expect(entries.every((n) => n.targetTab == 3), isTrue);
    expect(alerts(tasks: [task('Inspect crop', day, done: true)]), isEmpty);
  });

  test('officer alert requires successful fetch; changed text has a different key', () {
    expect(alerts(), isEmpty);
    final first = alerts(guidanceLoaded: true).single;
    final identical = alerts(guidanceLoaded: true).single;
    final changed = alerts(guidanceLoaded: true, en: 'New inspection guidance.').single;
    expect(first.id, identical.id);
    expect(first.id, isNot(changed.id));
    expect(first.body(true), 'බෝග පරීක්ෂා කරන්න.');
    final read = updateReadNoticeIds([], [first]);
    expect(read, contains(first.id));
    expect(read, isNot(contains(changed.id)));
    expect(updateReadNoticeIds(read, [changed]), [changed.id]);
  });

  test('follow-ups exclude healthy, demo and already-noted records', () {
    final entries = alerts(records: [
      record('Late blight'), record('Healthy'), record('Healthy leaf'),
      record('Early blight', demo: true),
      record('Leaf mold', note: 'Checked plant.'),
      record('Uncertain - officer review'),
    ]);
    expect(entries.length, 2);
    expect(entries.every((n) => n.kind == AgriNoticeKind.followUp && n.targetTab == 4), isTrue);
    expect(entries.first.bodyEn, contains('not a diagnosis'));
    expect(alerts(records: [record('Late blight', note: 'Rechecked.')]), isEmpty);
  });

  test('read state stable across rebuilds; category and destination are correct', () {
    final list = alerts(
      weather: readings(92, 0), tasks: [task('Review field', day)],
      records: [record('Late blight')], guidanceLoaded: true,
    );
    expect(list.map((n) => n.targetTab).toList(), [2, 3, 0, 4]);
    final read = updateReadNoticeIds([], list);
    expect(read.toSet().length, 4);
    expect(updateReadNoticeIds(read, list).toSet(), read.toSet());
    expect(list.where((n) => !read.contains(n.id)), isEmpty);
  });

  test('a due-today activity becomes overdue the next day', () {
    final a = alerts(tasks: [task('Inspect crop', day)]).single;
    final b = alerts(tasks: [task('Inspect crop', day)], today: '2026-11-28').single;
    expect(a.id, isNot(b.id));
    expect(b.titleEn, 'Overdue farm activity');
  });
}
