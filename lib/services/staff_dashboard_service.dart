import '../core/api_client.dart';
import '../models/dashboard.dart';
import '../models/student.dart';

class StaffDashboardService {
  final _client = ApiClient.instance;

  Future<StaffDashboardData> getDashboard() async {
    final res = await _client.get('/api/dashboard');
    return StaffDashboardData.fromJson(res.data as Map<String, dynamic>);
  }

  /// Students and faculty whose birthday is today (admin only).
  Future<List<BirthdayPerson>> getBirthdaysToday() async {
    final res = await _client.get('/api/dashboard/birthdays-today');
    return (res.data as List).map((e) => BirthdayPerson.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<AbsentStudent>> getAbsentToday() async {
    final res = await _client.get('/api/dashboard/absent-today');
    return (res.data as List).map((e) => AbsentStudent.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<AbsentStudent>> getPresentToday() async {
    final res = await _client.get('/api/dashboard/present-today');
    return (res.data as List).map((e) => AbsentStudent.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Payments received in one calendar month (admin only).
  Future<List<FeePayment>> getFeesOfMonth(DateTime month) async {
    final res = await _client.get('/api/dashboard/fees-this-month?year=${month.year}&month=${month.month}');
    final data = res.data as Map<String, dynamic>;
    // A server without the month filter ignores the parameters and sends the current month without saying which
    // month it is; showing that under another month's name would be wrong, so stop here.
    final now = DateTime.now();
    final isCurrent = month.year == now.year && month.month == now.month;
    if (!isCurrent && (data['year'] != month.year || data['month'] != month.month)) {
      throw ApiException('Older months need the website update. Please publish the latest web version.');
    }
    return (data['payments'] as List? ?? []).map((e) => FeePayment.fromJson(e as Map<String, dynamic>)).toList();
  }
}
