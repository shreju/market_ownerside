import 'package:firebase_core/firebase_core.dart'
    show Firebase, FirebaseException;
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:ownerside/pages/features/item_controller/menu_page_ui/dashboard_item.dart';

class ItemService {
  final _itemsRef = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: 'https://shopping-cart-19b2b-default-rtdb.firebaseio.com/',
  ).ref('items');

  Future<void> addItem({
    required String name,
    required String category,
    required double price,
    required IconData icon,
    double mrp = 0,
    int stock = 0,
    String barcode = '',
    bool isAvailable = true,
  }) async {
    print('🟢 STEP 1: addItem called with name=$name');

    try {
      print('🟢 STEP 2: About to push to Firebase');

      await _itemsRef.push().set({
        'name': name,
        'category': category,
        'price': price,
        'mrp': mrp,
        'stock': stock,
        'barcode': barcode,
        'iconCode': icon.codePoint,
        'iconFontFamily': icon.fontFamily,
        'isAvailable': isAvailable,
        'createdAt': ServerValue.timestamp,
      });

      print('🟢 STEP 3: Successfully written to Firebase');
    } on FirebaseException catch (e) {
      print('🔴 FIREBASE ERROR: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      print('🔴 OTHER ERROR: $e');
      rethrow;
    }
  }

  Stream<List<ItemModel>> getItemsStream() {
    return _itemsRef.onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw == null) return <ItemModel>[];
      final map = raw as Map<dynamic, dynamic>;
      return map.entries
          .map(
            (entry) =>
                ItemModel.fromMap(entry.key.toString(), entry.value as Map),
          )
          .toList();
    });
  }

  Future<void> updateAvailability(String key, bool isAvailable) async {
    await _itemsRef.child(key).update({'isAvailable': isAvailable});
  }

  Future<void> updateItem({
    required String firebaseKey,
    required String name,
    required String category,
    required double price,
    double mrp = 0,
    int stock = 0,
    String barcode = '',
    IconData? icon,
  }) async {
    final updates = <String, dynamic>{
      'name': name,
      'category': category,
      'price': price,
      'mrp': mrp,
      'stock': stock,
      'barcode': barcode,
    };
    if (icon != null) {
      updates['iconCode'] = icon.codePoint;
      updates['iconFontFamily'] = icon.fontFamily;
    }
    await _itemsRef.child(firebaseKey).update(updates);
  }

  Future<void> deleteItem(String firebaseKey) async {
    await _itemsRef.child(firebaseKey).remove();
  }

  /// Bulk-import items from a parsed list (CSV / Excel rows).
  /// Each map must have: 'name' (String), 'category' (String), 'price' (num).
  /// Optional: 'iconCode' (int), 'iconFontFamily' (String).
  /// Returns the number of items successfully written.
  Future<int> addItemsBulk(
    List<Map<String, dynamic>> rows, {
    void Function(int loaded, int total)? onProgress,
  }) async {
    int count = 0;
    final total = rows.length;
    onProgress?.call(0, total);

    for (final row in rows) {
      try {
        final name = row['name']?.toString().trim() ?? '';
        if (name.isEmpty) {
          onProgress?.call(count, total);
          continue;
        }

        final category = row['category']?.toString().trim() ?? 'Grocery';
        final price = double.tryParse(row['price']?.toString() ?? '') ?? 0.0;
        final iconCode =
            row['iconCode'] as int? ?? Icons.shopping_cart.codePoint;
        final iconFontFamily =
            row['iconFontFamily']?.toString() ?? 'MaterialIcons';

        final mrp = double.tryParse(row['mrp']?.toString() ?? '') ?? 0.0;
        final barcode = row['barcode']?.toString().trim() ?? '';
        final stockRaw = row['stock'];
        int stock = 0;
        if (stockRaw is num) {
          stock = stockRaw.toInt();
        } else if (stockRaw != null) {
          final d = double.tryParse(stockRaw.toString().replaceAll(',', '').trim()) ?? 0.0;
          stock = d > 0 && d < 1 ? 1 : d.round();
        }

        await _itemsRef.push().set({
          'name': name,
          'category': category,
          'price': price,
          'mrp': mrp,
          'stock': stock,
          'barcode': barcode,
          'iconCode': iconCode,
          'iconFontFamily': iconFontFamily,
          'isAvailable': true,
          'createdAt': ServerValue.timestamp,
        });
        count++;
        onProgress?.call(count, total);
      } on FirebaseException catch (e) {
        print('🔴 BULK IMPORT FIREBASE ERROR: ${e.code} - ${e.message}');
      } catch (e) {
        print('🔴 BULK IMPORT ERROR: $e');
      }
    }
    return count;
  }
}
