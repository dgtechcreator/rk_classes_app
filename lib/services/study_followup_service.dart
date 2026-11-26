import '../core/api_client.dart';

int _i(dynamic v) => v == null ? 0 : (v is int ? v : int.tryParse(v.toString()) ?? 0);
double? _dN(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));
String? _s(dynamic v) {
  final t = v?.toString();
  return t == null || t.isEmpty ? null : t;
}

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// One study follow-up: a call to the parents about the studies ("Call") or an oral test ("Oral").
class StudyEntry {
  StudyEntry.fromJson(Map<String, dynamic> j)
      : id = _i(j['followupId']),
        studentId = _i(j['studentId']),
        studentName = (j['studentName'] ?? '').toString(),
        group = [j['className'], j['sectionName'], j['batchName']].where((e) => e != null && e.toString().trim().isNotEmpty).join(' · '),
        at = DateTime.tryParse((j['at'] ?? '').toString()) ?? DateTime.now(),
        followedByName = (j['followedByName'] ?? '').toString(),
        followedBy = j['followedBy'] == null ? null : _i(j['followedBy']),
        kind = (j['kind'] ?? 'Call').toString(),
        mode = _s(j['mode']),
        spokeTo = _s(j['spokeTo']),
        category = _s(j['category']),
        outcome = _s(j['outcome']),
        subject = _s(j['subject']),
        topic = _s(j['topic']),
        result = _s(j['result']),
        marks = _dN(j['marks']),
        outOf = _dN(j['outOf']),
        parentSaid = _s(j['parentSaid']),
        notes = _s(j['notes']),
        nextDate = DateTime.tryParse((j['nextDate'] ?? '').toString()),
        parentNotified = j['parentNotified'] == true;
  final int id, studentId;
  final String studentName, group, followedByName, kind;
  final DateTime at;
  final int? followedBy;
  final String? mode, spokeTo, category, outcome, subject, topic, result, parentSaid, notes;
  final double? marks, outOf;
  final DateTime? nextDate;
  final bool parentNotified;

  bool get isOral => kind == 'Oral';
  String get score => marks != null && (outOf ?? 0) > 0 ? '${_num(marks!)}/${_num(outOf!)}' : '';
}

class StudyStudentRow {
  StudyStudentRow.fromJson(Map<String, dynamic> j)
      : studentId = _i(j['studentId']),
        name = (j['studentName'] ?? '').toString(),
        admissionNo = (j['admissionNo'] ?? '').toString(),
        group = [j['className'], j['sectionName'], j['batchName']].where((e) => e != null && e.toString().trim().isNotEmpty).join(' · '),
        phone = (j['phone'] ?? '').toString(),
        calls = _i(j['calls']),
        orals = _i(j['orals']),
        gave = _i(j['gave']),
        partly = _i(j['partly']),
        couldNot = _i(j['couldNot']),
        nextDate = DateTime.tryParse((j['nextDate'] ?? '').toString()),
        due = j['due'] == true,
        last = j['last'] == null ? null : StudyEntry.fromJson(j['last'] as Map<String, dynamic>);
  final int studentId, calls, orals, gave, partly, couldNot;
  final String name, admissionNo, group, phone;
  final DateTime? nextDate;
  final bool due;
  final StudyEntry? last;
}

class StudySummary {
  StudySummary.fromJson(Map<String, dynamic> j)
      : total = _i(j['total']),
        calls = _i(j['calls']),
        orals = _i(j['orals']),
        gave = _i(j['gave']),
        partly = _i(j['partly']),
        couldNot = _i(j['couldNot']),
        students = _i(j['students']),
        dueStudents = _i(j['dueStudents']),
        entries = ((j['entries'] as List?) ?? const []).map((e) => StudyEntry.fromJson(e as Map<String, dynamic>)).toList(),
        studentRows = ((j['studentRows'] as List?) ?? const []).map((e) => StudyStudentRow.fromJson(e as Map<String, dynamic>)).toList();
  final int total, calls, orals, gave, partly, couldNot, students, dueStudents;
  final List<StudyEntry> entries;
  final List<StudyStudentRow> studentRows;
}

/// The newest oral test of a student (fills {subject} {topic} {result} {marks} of a message).
class LastOral {
  LastOral({this.date, this.subject, this.topic, this.result, this.marks, this.outOf});
  LastOral.fromJson(Map<String, dynamic> j)
      : date = DateTime.tryParse((j['date'] ?? '').toString()),
        subject = _s(j['subject']),
        topic = _s(j['topic']),
        result = _s(j['result']),
        marks = _dN(j['marks']),
        outOf = _dN(j['outOf']);
  final DateTime? date;
  final String? subject, topic, result;
  final double? marks, outOf;
  String get score => marks != null && (outOf ?? 0) > 0 ? '${_num(marks!)}/${_num(outOf!)}' : '';
}

/// A student of the batch-wise list, with phone numbers and follow-up figures.
class StudyBatchStudent {
  StudyBatchStudent({
    required this.studentId, required this.name, this.admissionNo = '', this.className = '', this.sectionName = '', this.batchName = '',
    this.phone = '', this.fatherPhone = '', this.motherPhone = '', this.calls = 0, this.orals = 0, this.due = false, this.nextDate, this.lastAt, this.lastOral,
  });
  StudyBatchStudent.fromJson(Map<String, dynamic> j)
      : studentId = _i(j['studentId']),
        name = (j['name'] ?? '').toString(),
        admissionNo = (j['admissionNo'] ?? '').toString(),
        className = (j['className'] ?? '').toString(),
        sectionName = (j['sectionName'] ?? '').toString(),
        batchName = (j['batchName'] ?? '').toString(),
        phone = (j['phone'] ?? '').toString(),
        fatherPhone = (j['fatherPhone'] ?? '').toString(),
        motherPhone = (j['motherPhone'] ?? '').toString(),
        calls = _i(j['calls']),
        orals = _i(j['orals']),
        due = j['due'] == true,
        nextDate = DateTime.tryParse((j['nextDate'] ?? '').toString()),
        lastAt = DateTime.tryParse((j['lastAt'] ?? '').toString()),
        lastOral = j['lastOral'] == null ? null : LastOral.fromJson(j['lastOral'] as Map<String, dynamic>);
  final int studentId, calls, orals;
  final String name, admissionNo, className, sectionName, batchName, phone, fatherPhone, motherPhone;
  final bool due;
  final DateTime? nextDate, lastAt;
  final LastOral? lastOral;
}

class StudyStudent {
  StudyStudent.fromJson(Map<String, dynamic> j)
      : id = _i((j['student'] as Map)['studentId']),
        className = ((j['student'] as Map)['className'] ?? '').toString(),
        sectionName = ((j['student'] as Map)['sectionName'] ?? '').toString(),
        name = ((j['student'] as Map)['name'] ?? '').toString(),
        admissionNo = ((j['student'] as Map)['admissionNo'] ?? '').toString(),
        group = [(j['student'] as Map)['className'], (j['student'] as Map)['sectionName'], (j['student'] as Map)['batchName']]
            .where((e) => e != null && e.toString().trim().isNotEmpty)
            .join(' · '),
        phones = [
          ('Student', (j['student'] as Map)['phone']),
          ('Father', (j['student'] as Map)['fatherPhone']),
          ('Mother', (j['student'] as Map)['motherPhone']),
        ].where((p) => p.$2 != null && p.$2.toString().trim().isNotEmpty).map((p) => (p.$1, p.$2.toString())).toList(),
        calls = _i((j['totals'] as Map)['calls']),
        orals = _i((j['totals'] as Map)['orals']),
        gave = _i((j['totals'] as Map)['gave']),
        partly = _i((j['totals'] as Map)['partly']),
        couldNot = _i((j['totals'] as Map)['couldNot']),
        history = ((j['followups'] as List?) ?? const [])
            .map((e) => (StudyEntry.fromJson((e as Map)['entry'] as Map<String, dynamic>), e['canDelete'] == true))
            .toList();
  final int id, calls, orals, gave, partly, couldNot;
  final String name, admissionNo, group, className, sectionName;
  final List<(String, String)> phones;
  final List<(StudyEntry, bool)> history;

  String _phone(String label) => phones.where((p) => p.$1 == label).map((p) => p.$2).firstOrNull ?? '';

  /// This student as a message recipient.
  StudyBatchStudent get recipient {
    final oral = history.map((h) => h.$1).where((e) => e.isOral).firstOrNull;
    return StudyBatchStudent(
      studentId: id, name: name, admissionNo: admissionNo, className: className, sectionName: sectionName,
      phone: _phone('Student'), fatherPhone: _phone('Father'), motherPhone: _phone('Mother'),
      lastOral: oral == null ? null : LastOral(date: oral.at, subject: oral.subject, topic: oral.topic, result: oral.result, marks: oral.marks, outOf: oral.outOf),
    );
  }
}

class StudyStudentHit {
  StudyStudentHit.fromJson(Map<String, dynamic> j)
      : studentId = _i(j['studentId']),
        name = (j['fullName'] ?? '').toString(),
        admissionNo = (j['admissionNo'] ?? '').toString(),
        group = [j['className'], j['sectionName']].where((e) => e != null && e.toString().trim().isNotEmpty).join(' · ');
  final int studentId;
  final String name, admissionNo, group;
}

class StudyFollowupService {
  final _client = ApiClient.instance;
  static String _d2(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static const modes = ['Call', 'WhatsApp', 'Visit', 'SMS', 'Other'];
  static const spokeTo = ['Father', 'Mother', 'Student', 'Other'];
  static const categories = ['Studies in general', 'Test marks', 'Homework / practice', 'Attendance / regularity', 'Behaviour / attention', 'Oral test', 'Other'];
  static const outcomes = [
    'Parent will take care',
    'Needs more attention',
    'Improving',
    'Parent satisfied',
    'Parent has a complaint',
    'No answer',
    'Phone switched off',
    'Wrong number',
    'Other',
  ];
  static const results = ['Gave it', 'Partly', 'Could not give', 'Not taken'];

  Map<String, dynamic> _q({String? q, String? kind, String? result, String? status, DateTime? from, DateTime? to}) => {
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        'kind': ?kind,
        'result': ?result,
        'status': ?status,
        if (from != null) 'from': _d2(from),
        if (to != null) 'to': _d2(to),
      };

  Future<StudySummary> summary({String? q, String? kind, String? result, String? status, DateTime? from, DateTime? to}) async {
    final res = await _client.get('/api/study-followups/summary', query: _q(q: q, kind: kind, result: result, status: status, from: from, to: to));
    return StudySummary.fromJson(res.data as Map<String, dynamic>);
  }

  Future<StudyStudent> student(int id, {String? kind, DateTime? from, DateTime? to}) async =>
      StudyStudent.fromJson((await _client.get('/api/study-followups/student/$id', query: _q(kind: kind, from: from, to: to))).data as Map<String, dynamic>);

  Future<List<StudyStudentHit>> searchStudents(String q) async {
    if (q.trim().length < 2) return [];
    final res = await _client.get('/api/study-followups/students', query: {'q': q.trim()});
    return (res.data as List).map((e) => StudyStudentHit.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<String>> subjects() async {
    final res = await _client.get('/api/study-followups/options');
    return ((res.data as Map)['subjects'] as List? ?? const []).map((e) => e.toString()).toList();
  }

  /// Every active student with follow-up figures, for the batch-wise view.
  Future<List<StudyBatchStudent>> batchStudents() async {
    final res = await _client.get('/api/study-followups/batch-students');
    return (res.data as List).map((e) => StudyBatchStudent.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Sends the (already filled-in) message of each student to the parents' app. Returns how many were sent.
  Future<int> sendMessages(Map<int, String> messages) async {
    final res = await _client.post('/api/study-followups/message', data: {
      'messages': [for (final m in messages.entries) {'studentId': m.key, 'message': m.value}],
    });
    return _i((res.data as Map)['sent']);
  }

  Future<void> add(Map<String, dynamic> body) async => _client.post('/api/study-followups/add', data: body);

  Future<void> delete(int id) async => _client.post('/api/study-followups/$id/delete');

  static String day(DateTime? d) => d == null ? '' : _d2(d);

  /// A link that downloads the Excel file (CSV). It opens outside the app, so the token travels in the link (same as the other exports).
  String exportUrl({String? q, String? kind, String? result, String? status, DateTime? from, DateTime? to}) {
    final p = _q(q: q, kind: kind, result: result, status: status, from: from, to: to).map((k, v) => MapEntry(k, v.toString()));
    p['token'] = _client.token ?? '';
    return Uri.parse('${ApiConfig.baseUrl}/api/study-followups/export').replace(queryParameters: p).toString();
  }
}
