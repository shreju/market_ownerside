import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

enum SuggestionStatus { pending, approved, rejected }

class SuggestionModel {
  final String id;
  final String customerName;
  final String customerUid;
  final String message;
  final SuggestionStatus status;
  final DateTime createdAt;
  final String ownerUid;

  const SuggestionModel({
    required this.id,
    required this.customerName,
    required this.customerUid,
    required this.message,
    required this.status,
    required this.createdAt,
    required this.ownerUid,
  });

  factory SuggestionModel.fromMap(String id, Map<dynamic, dynamic> map) {
    SuggestionStatus status;
    switch ((map['status'] ?? 'pending').toString()) {
      case 'approved':
        status = SuggestionStatus.approved;
        break;
      case 'rejected':
        status = SuggestionStatus.rejected;
        break;
      default:
        status = SuggestionStatus.pending;
    }

    return SuggestionModel(
      id: id,
      customerName: (map['customerName'] ?? 'Anonymous').toString(),
      customerUid: (map['customerUid'] ?? '').toString(),
      message: (map['message'] ?? '').toString(),
      status: status,
      createdAt:
          DateTime.tryParse((map['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      ownerUid: (map['ownerUid'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
    'customerName': customerName,
    'customerUid': customerUid,
    'message': message,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'ownerUid': ownerUid,
  };
}

class SuggestionsService {
  static final _ref = FirebaseDatabase.instance.ref('suggestions');

  /// Stream all suggestions for an owner
  static Stream<List<SuggestionModel>> suggestionsStream(String ownerUid) {
    return _ref.child(ownerUid).onValue.map((event) {
      try {
        final snap = event.snapshot;
        if (!snap.exists || snap.value == null) return <SuggestionModel>[];
        final raw = Map<dynamic, dynamic>.from(snap.value as Map);
        final list =
            raw.entries
                .map(
                  (e) => SuggestionModel.fromMap(
                    e.key.toString(),
                    Map<dynamic, dynamic>.from(e.value as Map),
                  ),
                )
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      } catch (e) {
        debugPrint('SuggestionsService.suggestionsStream error: $e');
        return <SuggestionModel>[];
      }
    }).asBroadcastStream();
  }

  /// Stream only pending suggestions (for dashboard widget)
  static Stream<List<SuggestionModel>> pendingStream(String ownerUid) {
    return suggestionsStream(ownerUid).map(
      (list) =>
          list.where((s) => s.status == SuggestionStatus.pending).toList(),
    );
  }

  /// Approve a suggestion
  static Future<void> approve(String ownerUid, String id) async {
    try {
      await _ref.child('$ownerUid/$id').update({'status': 'approved'});
    } catch (e) {
      debugPrint('SuggestionsService.approve error: $e');
      rethrow;
    }
  }

  /// Reject a suggestion
  static Future<void> reject(String ownerUid, String id) async {
    try {
      await _ref.child('$ownerUid/$id').update({'status': 'rejected'});
    } catch (e) {
      debugPrint('SuggestionsService.reject error: $e');
      rethrow;
    }
  }

  /// Delete a suggestion
  static Future<void> delete(String ownerUid, String id) async {
    try {
      await _ref.child('$ownerUid/$id').remove();
    } catch (e) {
      debugPrint('SuggestionsService.delete error: $e');
      rethrow;
    }
  }

  /// Customer submits a suggestion (called from customer app)
  static Future<void> submitSuggestion({
    required String ownerUid,
    required String customerName,
    required String customerUid,
    required String message,
  }) async {
    try {
      final newRef = _ref.child(ownerUid).push();
      await newRef.set(
        SuggestionModel(
          id: '',
          customerName: customerName,
          customerUid: customerUid,
          message: message,
          status: SuggestionStatus.pending,
          createdAt: DateTime.now(),
          ownerUid: ownerUid,
        ).toMap(),
      );
    } catch (e) {
      debugPrint('SuggestionsService.submitSuggestion error: $e');
      rethrow;
    }
  }
}
