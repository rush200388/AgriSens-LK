import 'dart:convert';

/// Derived, account-specific alerts. No simulated weather or model results.
enum AgriNoticeKind { weather, task, guidance, followUp }

class AgriNotice {
  final String id;
  final AgriNoticeKind kind;
  final String titleEn, titleSi, bodyEn, bodySi;
  final int targetTab;
  const AgriNotice({
    required this.id, required this.kind,
    required this.titleEn, required this.titleSi,
    required this.bodyEn, required this.bodySi,
    required this.targetTab,
  });
  String title(bool si) => si ? titleSi : titleEn;
  String body(bool si) => si ? bodySi : bodyEn;
}

String _key(List<String> parts) => jsonEncode(parts);
String _text(Object? value) => value is String ? value.trim() : '';

/// Only strictly valid calendar dates, in the same format as the farm calendar.
String? _day(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return null;
  }
  final parsed = DateTime.tryParse(value);
  return parsed != null && parsed.toIso8601String().substring(0, 10) == value
      ? value : null;
}

/// Active alerts are always generated from real loaded data.
/// Stable keys deduplicate identical rows and preserve read state on restart.
List<AgriNotice> buildFarmNotices({
  required String today,
  required String district,
  required Map<String, dynamic>? weather,
  required bool currentDistrictWeather,
  required List<Map<String, dynamic>> tasks,
  required List<Map<String, dynamic>> records,
  required bool guidanceLoaded,
  required String guidanceEn,
  required String guidanceSi,
}) {
  final notices = <String, AgriNotice>{};
  void add(AgriNotice entry) { notices.putIfAbsent(entry.id, () => entry); }

  final current = weather?['current'];
  if (currentDistrictWeather && current is Map) {
    final time = _text(current['time']);
    final humidity = current['relative_humidity_2m'];
    final rain = current['precipitation'];
    // The existing weather API supplies local Sri Lankan time.
    // Never re-use yesterday's or another district's observations.
    if (time.startsWith('${today}T') &&
        humidity is num && humidity.isFinite && rain is num && rain.isFinite &&
        humidity >= 0 && humidity <= 100 && rain >= 0 &&
        (humidity >= 80 || rain > 0)) {
      add(AgriNotice(
        id: _key(['weather', district, today]),
        kind: AgriNoticeKind.weather, targetTab: 2,
        titleEn: 'Weather risk alert', titleSi: 'කාලගුණ අවදානම් දැනුම්දීම',
        bodyEn: '$district • Humidity ${humidity.toStringAsFixed(0)}% • Rain ${rain.toStringAsFixed(1)} mm. Inspect crops for unusual symptoms. This is a moisture-risk rule, not a disease forecast.',
        bodySi: '$district • ආර්ද්‍රතාව ${humidity.toStringAsFixed(0)}% • වර්ෂාව ${rain.toStringAsFixed(1)} mm. බෝගවල අසාමාන්‍ය ලක්ෂණ පරීක්ෂා කරන්න. මෙය රෝග නිශ්චයක් නොවේ.',
      ));
    }
  }

  for (final task in tasks) {
    final title = _text(task['title']);
    final day = _day(task['date']);
    if (task['done'] == true || title.isEmpty || day == null ||
        day.compareTo(today) > 0) continue;
    final overdue = day.compareTo(today) < 0;
    add(AgriNotice(
      id: _key(['task', title, day, overdue ? 'overdue' : 'today']),
      kind: AgriNoticeKind.task, targetTab: 3,
      titleEn: overdue ? 'Overdue farm activity' : 'Farm activity today',
      titleSi: overdue ? 'කල් ඉකුත් වූ ගොවි කාර්යය' : 'අද ගොවි කාර්යය',
      bodyEn: '$title • Due $day. Open your crop calendar to review this activity.',
      bodySi: '$title • නියමිත දිනය $day. මෙම කාර්යය දින දර්ශනයෙන් බලන්න.',
    ));
  }

  final en = guidanceEn.trim();
  final si = guidanceSi.trim();
  if (guidanceLoaded && en.isNotEmpty && si.isNotEmpty) {
    add(AgriNotice(
      id: _key(['guidance', en, si]),
      kind: AgriNoticeKind.guidance, targetTab: 0,
      titleEn: 'Officer guidance available', titleSi: 'නිලධාරී උපදෙස් තිබේ',
      bodyEn: en, bodySi: si,
    ));
  }

  for (final record in records) {
    final crop = _text(record['crop']);
    final label = _text(record['label']);
    final day = _day(record['date']);
    final note = _text(record['note']);
    final lower = label.toLowerCase();
    // Follow-up only for real, saved, non-healthy predictions without notes.
    // Uncertain / unsupported predictions are review requests, not diagnoses.
    if (record['demo'] != false || crop.isEmpty || label.isEmpty ||
        lower == 'healthy' || lower == 'healthy leaf' ||
        day == null || day.compareTo(today) > 0 || note.isNotEmpty) continue;
    add(AgriNotice(
      id: _key(['followUp', crop, label, day]),
      kind: AgriNoticeKind.followUp, targetTab: 4,
      titleEn: 'Review saved prediction', titleSi: 'සුරැකි පරීක්ෂණය නැවත බලන්න',
      bodyEn: '$crop • $label • $day. Recheck the plant, record observations and contact an agriculture officer if needed. A model prediction is not a diagnosis.',
      bodySi: '$crop • $label • $day. පැළය නැවත පරීක්ෂා කර නිරීක්ෂණ සටහන් කරන්න. අවශ්‍ය නම් කෘෂිකර්ම නිලධාරියෙකුගෙන් උපදෙස් ලබා ගන්න. AI ප්‍රතිඵලය තහවුරු කළ රෝග නිශ්චයක් නොවේ.',
    ));
  }
  return notices.values.toList(growable: false);
}

/// Keep active entries plus recent previously read items, with a bounded
/// history. The current guidance is identified by its exact bilingual text;
/// old guidance text is not retained in the read-state store.
List<String> updateReadNoticeIds(
  Iterable<String> previous, Iterable<AgriNotice> readNow,
) {
  final keys = previous.toSet();
  for (final notice in readNow) {
    if (notice.kind == AgriNoticeKind.guidance) {
      keys.removeWhere((key) => key.startsWith('["guidance",'));
    }
    keys.remove(notice.id);
    keys.add(notice.id);
  }
  // Farm state has at most 1000 entries in each list, so 2500 is ample for
  // current alerts; older resolved entries can expire from local read history.
  return keys.length > 2500 ? keys.skip(keys.length - 2500).toList() : keys.toList();
}
