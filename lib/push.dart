import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'main.dart';

// رابط الـ Worker من Cloudflare
const workerUrl = 'https://solitary-voice-c4f8.humj100300.workers.dev/';
const topics = {'صادر': 'sader', 'وارد': 'warid', 'أرشيف': 'archive', 'manager': 'manager'};

void startPush() {
  final fm = FirebaseMessaging.instance;
  FirebaseMessaging.onMessage.listen((m) => msg(m.notification?.body ?? 'رسالة جديدة'));
  FirebaseAuth.instance.authStateChanges().listen((user) async {
    try {
      await fm.requestPermission();
      final mine = topics[accounts[user?.uid]?.first];
      for (final t in topics.values) {
        t == mine ? await fm.subscribeToTopic(t) : await fm.unsubscribeFromTopic(t);
      }
    } catch (_) {}
  });
}

Future<void> notifyOthers(String box) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final token = await FirebaseAuth.instance.currentUser!.getIdToken();
    final req = await client.postUrl(Uri.parse(workerUrl));
    req.headers.set('Authorization', 'Bearer $token');
    req.headers.contentType = ContentType('application', 'json', charset: 'utf-8');
    req.add(utf8.encode(jsonEncode({'box': box})));
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) msg('لم يُرسل الإشعار (${res.statusCode}): $body');
  } catch (e) {
    msg('لم يُرسل الإشعار: $e');
  } finally {
    client.close();
  }
}
