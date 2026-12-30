import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart';

const releasesApi = 'https://api.github.com/repos/Hussein1988-ops/sader-web/releases/latest';
const currentBuild = int.fromEnvironment('BUILD');

Future<void> checkUpdate(BuildContext context) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(Uri.parse(releasesApi));
    req.headers.set('User-Agent', 'sader-warid');
    final res = await req.close();
    if (res.statusCode != 200) return msg('لا يوجد إصدار منشور بعد (${res.statusCode})');
    final data = jsonDecode(await res.transform(utf8.decoder).join());
    final latest = int.tryParse('${data['tag_name']}'.replaceAll('v', '')) ?? 0;
    if (latest <= currentBuild) return msg('أنت تستخدم أحدث إصدار ($currentBuild)');
    final apk = (data['assets'] as List).firstWhere((a) => '${a['name']}'.endsWith('.apk'));
    if (!context.mounted) return;
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
        title: const Text('يوجد تحديث جديد'),
        content: Text('الإصدار $latest متوفر، وإصدارك $currentBuild. بعد التنزيل افتح الملف واضغط تثبيت.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لاحقاً')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تنزيل')),
        ]));
    if (ok == true) await launchUrl(Uri.parse(apk['browser_download_url']), mode: LaunchMode.externalApplication);
  } catch (_) {
    msg('تعذر البحث عن تحديث، تأكد من الإنترنت');
  } finally {
    client.close();
  }
}
