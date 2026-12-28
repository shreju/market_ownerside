import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';

class NotificationService {
  // ── Paste your service account values here ──
  static const String _projectId = 'shopping-cart-19b2b';
  static const String _clientEmail =
      'firebase-adminsdk-fbsvc@shopping-cart-19b2b.iam.gserviceaccount.com';
  static const String _privateKey =
      '-----BEGIN PRIVATE KEY-----\nMIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQDCFq2p1Co9Czgx\n3hqGULZBm8CW2USVvRo8ROv/Dte9siogFt779kx4PE3wyG+XYt+6jaD2s/kSZIK6\n5Ues29ih8OSS3Wo/KJCPgsrz6bVoR9NcqLma+43VZFDomcNEL7AVLNQABP10gQKP\nukJ7An+QjfaKfQv6jRjwXAbNMyIBK//7k98OsERbbmDog2GxxEtxV8OPb/pSmRTv\nho5J0A/yqz51NuhDvrYD48nWL0w913yDOVl2JtCfQknnIjuPTJi4blxAgfDgoKAx\nchjG8n45n6P1yyLfnD2RbBAlRN1E8MDMXKEtpGu09GEe/4bxVZP6VNJNBO87vLGM\nLW+Gu0ZrAgMBAAECggEAD47GBLiv9BNPDoxC39f4ONuCMHVVCC22CY7t93saM9rK\ntQzJ4TRcHkBmcDHlsNX2BujgaYLoQoWrbWczyIYZrNpEidM7kR/jl2VadsfM/BsG\nm164/G5EPChqf3w7CN9LtyU2dZPw0lYFcKQmo3nO5BvFErloUud2UGbU2SQx1xpE\njDXKYgmqPI3KtWhixeG7JJZSQROoWsF38PZL2oDY2nxzhSNAxUh75iI/5uVBIKPg\nish+d9u0rTVU6OJ08M2WteKmgWsTlnYJ6uhcYC3/pXxJQo8FNKU/GvsCugwzXcUg\nLinVoVIGnE6iI3yr/aGNTsMrfT81IcbxGWvFUCbotQKBgQDnJWjAGsC56V46QpB3\nO5aMbzGmQeCa/MAXT0ZXvGHBeUg5anSxmfnO3VUF+gCg25BoEjDAY3joc1xPW8Hn\npP7HfoaPtQtsPA6tJGcRa9PQGNb1CLxS3RgsGfMy0lKJOi/fWoq5dBffkEq6x5Wr\nOnY1XuejQfBTkdJPh+5Byxua/QKBgQDW9TaY80LI6ctg25ZxwEACaGEMTPwEarBZ\nV3RIHX//g2VeRP+rCprzeBFvrfK9FpaIPR0QBMIQutYmX1+ic9i4Yl5zSkQp7//9\nlFszxcO90f+caSrpqKSkgdJl7fbdT0edg4S3FB0FAAJ/0EL9xIKljKb7PbohNmi6\nxw0wPdAnhwKBgQC3RIfrWMraHNgjJUfZ4ZsaOceJ5M2q1R+Q28AQLELt3bWQIIHp\nlwXkKMUS+gepgqzadyHESJpC48Sa/0uc2MtRbVZPduJZrLyON0CpJW9JnYhBu+1l\nXfuea+zRrMTYHRR76RP4ur16+rLlqP1YSAAVjOvoG43rFMFFYadc7ycyGQKBgGxM\nGnewh0Ml1tszhnZEv3r3D33dA1NOVQ6N6v2yLxySHG4EITMRIsPrCA3V+2eci7aT\n46KAYy1+lAm9Hzd/Wf57QM6g6fqe+b/OEKzixB1MQZWRvpb96gUfitrjqu4Q1Snc\nau656WztdlTinf2wFYpGdJI7pRy6hsUjJ9fYLJjdAoGBAM3BT5+LWKbnbX8LOYE0\nAINsJCc2f8zRHVTFnk/m/akxMvbfUW1PuXIwGwfejbbOkzTcv9DGmsUdzdWC38vx\nS2mReo3SUg0nS9nkFOfD6WxDNs1NWvpglOLJJnWIqj8BEpA6NV8DSljhZoNqGu42\nAd6ep87uieIT9B4uSzoaNDHZ\n-----END PRIVATE KEY-----\n';

  static const String _fcmUrl =
      'https://fcm.googleapis.com/v1/projects/$_projectId/messages:send';

  // ── Generate OAuth2 access token from service account ──
  static Future<String?> _getAccessToken() async {
    try {
      final now = DateTime.now();
      final jwt = JWT({
        'iss': _clientEmail,
        'scope': 'https://www.googleapis.com/auth/firebase.messaging',
        'aud': 'https://oauth2.googleapis.com/token',
        'iat': now.millisecondsSinceEpoch ~/ 1000,
        'exp': (now.millisecondsSinceEpoch ~/ 1000) + 3600,
      });

      final token = jwt.sign(
        RSAPrivateKey(_privateKey),
        algorithm: JWTAlgorithm.RS256,
      );

      final response = await http.post(
        Uri.parse('https://oauth2.googleapis.com/token'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
          'assertion': token,
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['access_token'] as String?;
      } else {
        debugPrint('NotificationService: token error — ${response.body}');
        return null;
      }
    } catch (e) {
      debugPrint('NotificationService._getAccessToken error: $e');
      return null;
    }
  }

  // ── Send a single notification to a token ──
  static Future<bool> _send({
    required String token,
    required String title,
    required String body,
    Map<String, String>? data,
  }) async {
    if (token.isEmpty) {
      debugPrint('NotificationService: empty token, skipping');
      return false;
    }

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null) {
        debugPrint('NotificationService: failed to get access token');
        return false;
      }

      final response = await http
          .post(
            Uri.parse(_fcmUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({
              'message': {
                'token': token,
                'notification': {'title': title, 'body': body},
                'android': {
                  'priority': 'HIGH',
                  'notification': {'sound': 'default'},
                },
                'apns': {
                  'payload': {
                    'aps': {'sound': 'default'},
                  },
                },
                'data': data ?? {},
              },
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        debugPrint('NotificationService: sent "$title" successfully');
        return true;
      } else {
        debugPrint(
          'NotificationService: HTTP ${response.statusCode} — ${response.body}',
        );
        return false;
      }
    } catch (e) {
      debugPrint('NotificationService._send error: $e');
      return false;
    }
  }

  // ─────────────────────────────────────────
  // Customer notifications
  // ─────────────────────────────────────────

  static Future<void> notifyCustomerOrderConfirmed({
    required String customerFcmToken,
    required String orderId,
    required double amount,
    required String username,
  }) async {
    await _send(
      token: customerFcmToken,
      title: '✅ Order Confirmed!',
      body:
          'Hi $username! Your order of ₹${amount.toStringAsFixed(0)} has been confirmed and is being prepared.',
      data: {'orderId': orderId, 'type': 'order_confirmed'},
    );
  }

  static Future<void> notifyCustomerOutForDelivery({
    required String customerFcmToken,
    required String orderId,
    required String username,
  }) async {
    await _send(
      token: customerFcmToken,
      title: '🚗 Order On the Way!',
      body:
          'Hi $username! Your order is out for delivery. Get ready to receive it!',
      data: {'orderId': orderId, 'type': 'out_for_delivery'},
    );
  }

  static Future<void> notifyCustomerOrderDelivered({
    required String customerFcmToken,
    required String orderId,
    required String username,
  }) async {
    await _send(
      token: customerFcmToken,
      title: '🎉 Order Delivered!',
      body:
          'Hi $username! Your order has been delivered. Thank you for shopping with us!',
      data: {'orderId': orderId, 'type': 'order_delivered'},
    );
  }

  // ✅ NEW — sent when owner marks payment as received
  static Future<void> notifyCustomerPaymentReceived({
    required String customerFcmToken,
    required String orderId,
    required double amount,
    required String username,
  }) async {
    await _send(
      token: customerFcmToken,
      title: '💰 Payment Received!',
      body:
          'Hi $username! We have received your payment of ₹${amount.toStringAsFixed(0)}. Thank you!',
      data: {'orderId': orderId, 'type': 'payment_received'},
    );
  }

  // ✅ NEW — sent when owner rejects the order
  static Future<void> notifyCustomerOrderRejected({
    required String customerFcmToken,
    required String orderId,
    required String username,
  }) async {
    await _send(
      token: customerFcmToken,
      title: '❌ Order Rejected',
      body:
          'Hi $username! Unfortunately your order could not be processed. Please contact us for help.',
      data: {'orderId': orderId, 'type': 'order_rejected'},
    );
  }

  // ─────────────────────────────────────────
  // Employee notification
  // ─────────────────────────────────────────

  static Future<void> notifyEmployeeOrderAssigned({
    required String employeeFcmToken,
    required String orderId,
    required String location,
    required double amount,
  }) async {
    await _send(
      token: employeeFcmToken,
      title: '📦 New Order Assigned!',
      body:
          'Order #${orderId.substring(1, 10)} — ₹${amount.toStringAsFixed(0)}\nDeliver to: $location',
      data: {'orderId': orderId, 'type': 'order_assigned'},
    );
  }

  // ─────────────────────────────────────────
  // FCM Token management
  // ─────────────────────────────────────────

  static Future<void> saveEmployeeFcmToken({
    required String ownerUid,
    required String employeeKey,
  }) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;

      await FirebaseDatabase.instance
          .ref('owners/$ownerUid/employees/$employeeKey')
          .update({'fcmToken': token});

      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        await FirebaseDatabase.instance
            .ref('owners/$ownerUid/employees/$employeeKey')
            .update({'fcmToken': newToken});
      });

      debugPrint('NotificationService: employee FCM token saved');
    } catch (e) {
      debugPrint('NotificationService.saveEmployeeFcmToken error: $e');
    }
  }

  static Future<void> requestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint(
      'NotificationService: permission — ${settings.authorizationStatus}',
    );
  }

  static Future<String?> getEmployeeFcmToken({
    required String ownerUid,
    required String employeeKey,
  }) async {
    try {
      final snap = await FirebaseDatabase.instance
          .ref('owners/$ownerUid/employees/$employeeKey/fcmToken')
          .get();
      return snap.exists ? snap.value?.toString() : null;
    } catch (e) {
      debugPrint('NotificationService.getEmployeeFcmToken error: $e');
      return null;
    }
  }
}
