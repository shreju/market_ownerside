import 'dart:io';
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

class AdModel {
  final String id;
  final String title;
  final String description;
  final String discountValue;
  final String discountType;
  final String target;
  final String startDate;
  final String endDate;
  final String bannerBase64; // ← base64 instead of URL
  final String ownerUid;
  final DateTime createdAt;
  final bool isActive;

  const AdModel({
    required this.id,
    required this.title,
    required this.description,
    required this.discountValue,
    required this.discountType,
    required this.target,
    required this.startDate,
    required this.endDate,
    required this.bannerBase64,
    required this.ownerUid,
    required this.createdAt,
    required this.isActive,
  });

  factory AdModel.fromMap(String id, Map<dynamic, dynamic> map) {
    return AdModel(
      id: id,
      title: (map['title'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      discountValue: (map['discountValue'] ?? '').toString(),
      discountType: (map['discountType'] ?? '%').toString(),
      target: (map['target'] ?? 'Store-wide').toString(),
      startDate: (map['startDate'] ?? '').toString(),
      endDate: (map['endDate'] ?? '').toString(),
      bannerBase64: (map['bannerBase64'] ?? '').toString(),
      ownerUid: (map['ownerUid'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((map['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      isActive: map['isActive'] != false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'discountValue': discountValue,
      'discountType': discountType,
      'target': target,
      'startDate': startDate,
      'endDate': endDate,
      'bannerBase64': bannerBase64,
      'ownerUid': ownerUid,
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive,
    };
  }

  /// Decode base64 back to image bytes for display
  Image get bannerImage {
    final bytes = base64Decode(bannerBase64);
    return Image.memory(bytes, fit: BoxFit.cover);
  }
}

class AdvService {
  static final _adsRef = FirebaseDatabase.instance.ref('ads');

  /// Convert image file to base64 string
  static Future<String> _toBase64(File image) async {
    try {
      final bytes = await image.readAsBytes();
      return base64Encode(bytes);
    } catch (e) {
      debugPrint('AdvService._toBase64 error: $e');
      rethrow;
    }
  }

  /// Save a new ad to Firebase — returns the new ad ID
  static Future<String> postAd({
    required String ownerUid,
    required String title,
    required String description,
    required String discountValue,
    required String discountType,
    required String target,
    required DateTime startDate,
    required DateTime endDate,
    required File bannerImage,
  }) async {
    try {
      // 1️⃣ Convert image to base64
      final bannerBase64 = await _toBase64(bannerImage);

      // 2️⃣ Build ad model
      final ad = AdModel(
        id: '',
        title: title,
        description: description,
        discountValue: discountValue,
        discountType: discountType,
        target: target,
        startDate: startDate.toIso8601String(),
        endDate: endDate.toIso8601String(),
        bannerBase64: bannerBase64,
        ownerUid: ownerUid,
        createdAt: DateTime.now(),
        isActive: true,
      );

      // 3️⃣ Push to Firebase under ads/{ownerUid}/{newId}
      final newRef = _adsRef.child(ownerUid).push();
      await newRef.set(ad.toMap());

      debugPrint('✅ Ad posted: ${newRef.key}');
      return newRef.key!;
    } catch (e) {
      debugPrint('AdvService.postAd error: $e');
      rethrow;
    }
  }

  /// Stream all ads for a specific owner
  static Stream<List<AdModel>> ownerAdsStream(String ownerUid) {
    return _adsRef.child(ownerUid).onValue.map((event) {
      try {
        final snap = event.snapshot;
        if (!snap.exists || snap.value == null) return <AdModel>[];
        final raw = Map<dynamic, dynamic>.from(snap.value as Map);
        final list = raw.entries
            .map(
              (e) => AdModel.fromMap(
                e.key.toString(),
                Map<dynamic, dynamic>.from(e.value as Map),
              ),
            )
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      } catch (e) {
        debugPrint('AdvService.ownerAdsStream error: $e');
        return <AdModel>[];
      }
    }).asBroadcastStream();
  }

  /// Toggle ad active/inactive
  static Future<void> toggleActive(
    String ownerUid,
    String adId,
    bool isActive,
  ) async {
    try {
      await _adsRef.child('$ownerUid/$adId').update({'isActive': isActive});
    } catch (e) {
      debugPrint('AdvService.toggleActive error: $e');
      rethrow;
    }
  }

  /// Delete an ad
  static Future<void> deleteAd(String ownerUid, String adId) async {
    try {
      await _adsRef.child('$ownerUid/$adId').remove();
      debugPrint('✅ Ad deleted: $adId');
    } catch (e) {
      debugPrint('AdvService.deleteAd error: $e');
      rethrow;
    }
  }

  /// Update an existing ad
  static Future<void> updateAd({
    required String ownerUid,
    required String adId,
    required String title,
    required String description,
    required String discountValue,
    required String discountType,
    required String target,
    required DateTime startDate,
    required DateTime endDate,
    required String bannerBase64,
  }) async {
    try {
      await _adsRef.child('$ownerUid/$adId').update({
        'title': title,
        'description': description,
        'discountValue': discountValue,
        'discountType': discountType,
        'target': target,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'bannerBase64': bannerBase64,
      });
      debugPrint('✅ Ad updated: $adId');
    } catch (e) {
      debugPrint('AdvService.updateAd error: $e');
      rethrow;
    }
  }
}
