import '../core/api_client.dart';

int _i(dynamic v) => v == null ? 0 : (v is num ? v.toInt() : int.tryParse(v.toString()) ?? 0);
double _d(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
String _s(dynamic v) => (v ?? '').toString();

/// A class + medium on the first screen of the test reports.
class ClassReportCard {
  ClassReportCard.fromJson(Map<String, dynamic> j)
      : classId = _i(j['classId']),
        sectionId = _i(j['sectionId']),
        className = _s(j['className']),
        sectionName = _s(j['sectionName']),
        students = _i(j['students']),
        papers = _i(j['papers']),
        appeared = _i(j['appeared']),
        average = _d(j['average']);
  final int classId, sectionId, students, papers, appeared;
  final String className, sectionName;
  final double average;
}

/// One paper (a test of one subject) and how the class did in it.
class ReportPaper {
  ReportPaper.fromJson(Map<String, dynamic> j)
      : key = _s(j['key']),
        examName = _s(j['examName']),
        subjectName = _s(j['subjectName']),
        testDate = DateTime.tryParse(_s(j['testDate'])),
        maxMarks = _i(j['maxMarks']),
        appeared = _i(j['appeared']),
        absent = _i(j['absent']),
        average = _d(j['average']),
        highest = _d(j['highest']),
        topper = _s(j['topper']);
  final String key, examName, subjectName, topper;
  final DateTime? testDate;
  final int maxMarks, appeared, absent;
  final double average, highest;
}

/// One student's result over all papers. [marks]: paper key -> marks, null = absent; no key = no entry.
class ReportStudent {
  ReportStudent.fromJson(Map<String, dynamic> j)
      : studentId = _i(j['studentId']),
        name = _s(j['fullName']),
        admissionNo = _s(j['admissionNo']),
        rollNo = _s(j['rollNo']),
        batchName = _s(j['batchName']),
        obtained = _d(j['obtained']),
        outOf = _d(j['outOf']),
        percentage = _d(j['percentage']),
        given = _i(j['given']),
        missed = _i(j['missed']),
        rank = j['rank'] == null ? null : _i(j['rank']),
        marks = {for (final e in ((j['marks'] as Map?) ?? const {}).entries) e.key.toString(): e.value == null ? null : _d(e.value)},
        counted = {for (final k in ((j['counted'] as List?) ?? const [])) k.toString()};
  final int studentId, given, missed;
  final String name, admissionNo, rollNo, batchName;
  final double obtained, outOf, percentage;
  final int? rank;
  final Map<String, double?> marks;
  /// The papers of the student's batch (the ones the percentage is out of).
  final Set<String> counted;
}

class ClassReport {
  ClassReport.fromJson(Map<String, dynamic> j)
      : papers = ((j['papers'] as List?) ?? const []).map((e) => ReportPaper.fromJson(e as Map<String, dynamic>)).toList(),
        students = ((j['students'] as List?) ?? const []).map((e) => ReportStudent.fromJson(e as Map<String, dynamic>)).toList();
  final List<ReportPaper> papers;
  final List<ReportStudent> students;
}

class ClassReportService {
  final _client = ApiClient.instance;

  Future<List<ClassReportCard>> classes() async {
    final res = await _client.get('/api/marks/class-reports');
    return (((res.data as Map)['classes'] as List?) ?? const []).map((e) => ClassReportCard.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<ClassReport> report(int classId, int sectionId) async {
    final res = await _client.get('/api/marks/class-report', query: {'classId': classId, 'sectionId': sectionId});
    return ClassReport.fromJson(res.data as Map<String, dynamic>);
  }
}
