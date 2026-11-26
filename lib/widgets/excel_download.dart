import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Downloads a list as an Excel file from the server. The link opens in the phone's browser, so the login token travels
/// in the link (same as the PDFs). [query] is read when tapped, so it carries the filters on screen.
Future<void> downloadExcel(BuildContext context, String path, [Map<String, Object?>? query]) async {
  final params = <String, String>{
    for (final e in (query ?? const <String, Object?>{}).entries)
      if (e.value != null && '${e.value}'.trim().isNotEmpty) e.key: '${e.value}'.trim(),
    'token': ApiClient.instance.token ?? '',
  };
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: params), mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) showSnack(context, 'Could not open the Excel file.', isError: true);
}

/// App bar button for [downloadExcel].
class ExcelButton extends StatelessWidget {
  const ExcelButton({super.key, required this.path, this.query, this.color});
  final String path;
  final Map<String, Object?> Function()? query;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
      icon: Icon(Icons.file_download_outlined, color: color), tooltip: 'Download Excel', onPressed: () => downloadExcel(context, path, query?.call()));
}

/// A card-sized [downloadExcel] button with a title, where an icon alone is easy to miss.
class ExcelDownloadTile extends StatelessWidget {
  const ExcelDownloadTile({super.key, required this.path, required this.title, required this.subtitle});
  final String path, title, subtitle;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.table_view_rounded, color: AppColors.success),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
          trailing: const Icon(Icons.file_download_outlined),
          onTap: () => downloadExcel(context, path),
        ),
      );
}
