import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:ownerside/pages/features/item_controller/menu_page_backend/dash_board_backend.dart';
import 'package:ownerside/pages/navigation/bottom_navigation.dart';
import 'package:ownerside/pages/themes/design_tokens.dart';

// ─── Data Models ─────────────────────────────────────────────────────────────
class ItemModel {
  final int id;
  final IconData icon;
  final String firebaseKey;
  final String name, category;
  final double price;
  final double mrp;
  final int stock;
  final String barcode;
  final bool isAvailable;
  const ItemModel({
    required this.id,
    required this.icon,
    required this.firebaseKey,
    required this.name,
    required this.category,
    required this.price,
    required this.mrp,
    required this.stock,
    required this.barcode,
    required this.isAvailable,
  });
  factory ItemModel.fromMap(String key, Map data) {
    return ItemModel(
      id: key.hashCode,
      firebaseKey: key,
      icon: IconData(data['iconCode'] ?? Icons.shopping_cart.codePoint),
      name: (data['name'] ?? ' ').toString(),
      category: (data['category'] ?? '').toString(),
      price: (data['price'] ?? 0).toDouble(),
      mrp: (data['mrp'] ?? 0).toDouble(),
      stock: (data['stock'] ?? 0) is int
          ? (data['stock'] ?? 0)
          : int.tryParse(data['stock'].toString()) ?? 0,
      barcode: (data['barcode'] ?? '').toString(),
      isAvailable: data['isAvailable'] ?? true,
    );
  }
}

const kCategories = [
  'All Categories',
  'Grocery',
  'Dairy',
  'Fruits & Veg',
  'Spices',
  'Oils',
  'Beverages',
  'Pulses',
  'Snacks',
  "Shampoo",
  "Detergent",
  "Soap",
];
const kAddCategories = [
  'Grocery',
  'Dairy',
  'Fruits & Veg',
  'Spices',
  'Beverages',
  'Snacks',
  'Pulses',
  'Oils',
  "Shampoo",
  "Detergent",
  "Soap",
];
const kStockFilters = ['All Stock', 'In Stock', 'Low Stock', 'Out of Stock'];
const kUnits = ['KG', 'L', 'ML', 'PCS', 'G', 'PACK', 'DOZEN'];
const kIconOptions = [
  Icons.shopping_cart,
  Icons.grass,
  Icons.local_drink,
  Icons.local_pizza,
  Icons.spa,
  Icons.inventory_2,
  Icons.circle,
  Icons.egg,
  Icons.grain,
  Icons.set_meal,
  Icons.eco,
  Icons.kitchen,
  Icons.cake,
  Icons.local_mall,
  Icons.cleaning_services,
  Icons.local_florist,
  Icons.opacity,
  Icons.blender,
  Icons.bakery_dining,
  Icons.icecream,
  Icons.lunch_dining,
  Icons.dinner_dining,
  Icons.fastfood,
  Icons.ramen_dining,
  Icons.coffee,
];

// ─── Helpers ──────────────────────────────────────────────────────────────────
({Color bg, Color text, Color border}) _statusStyle(
  BuildContext context,
  String s,
) {
  final t = Tk.of(context);
  switch (s) {
    case 'In Stock':
      return (bg: t.greenBg, text: kGreen, border: t.greenBorder);
    case 'Low Stock':
      return (bg: t.amberBg, text: kAmber, border: t.amberBorder);
    case 'Out of Stock':
      return (bg: t.redBg, text: kRed, border: t.redBorder);
    default:
      return (bg: t.slate100, text: t.textSecond, border: t.border);
  }
}

({Color bg, Color text}) _catStyle(BuildContext context, String c) {
  final t = Tk.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  // Category accent colors stay similar — slightly dimmed bg in dark mode.
  switch (c) {
    case 'Grocery':
      return (
        bg: isDark ? const Color(0xFF3A2418) : const Color(0xFFFFF1E8),
        text: const Color(0xFFE85F1F),
      );
    case 'Dairy':
      return (
        bg: isDark ? const Color(0xFF2A1F4A) : const Color(0xFFF5F3FF),
        text: const Color(0xFF6D28D9),
      );
    case 'Beverages':
      return (
        bg: isDark ? const Color(0xFF052E16) : const Color(0xFFECFDF5),
        text: const Color(0xFF065F46),
      );
    case 'Fruits & Veg':
      return (
        bg: isDark ? const Color(0xFF052E16) : const Color(0xFFF0FDF4),
        text: const Color(0xFF15803D),
      );
    case 'Spices':
      return (
        bg: isDark ? const Color(0xFF450A0A) : const Color(0xFFFFF1F2),
        text: const Color(0xFF9F1239),
      );
    case 'Oils':
      return (
        bg: isDark ? const Color(0xFF422006) : const Color(0xFFFFFBEB),
        text: const Color(0xFF92400E),
      );
    case 'Pulses':
      return (
        bg: isDark ? const Color(0xFF0C2A4A) : const Color(0xFFF0F9FF),
        text: const Color(0xFF0369A1),
      );
    case 'Snacks':
      return (
        bg: isDark ? const Color(0xFF3A2418) : const Color(0xFFFFF7ED),
        text: const Color(0xFF9A3412),
      );
    default:
      return (bg: t.slate100, text: t.textSecond);
  }
}

// ─── Badge ────────────────────────────────────────────────────────────────────
class _Badge extends StatelessWidget {
  final String label;
  final Color bg, text, border;
  const _Badge({
    required this.label,
    required this.bg,
    required this.text,
    required this.border,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: text,
            fontFamily: 'Poppins',
          ),
        ),
      ],
    ),
  );
}

// ─── Form Field ───────────────────────────────────────────────────────────────
class _Field extends StatelessWidget {
  final String label, hint;
  final TextEditingController ctrl;
  final TextInputType? kb;
  final int lines;
  const _Field({
    required this.label,
    required this.hint,
    required this.ctrl,
    this.kb,
    this.lines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            fontFamily: 'Poppins',
            color: t.textSecond,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: ctrl,
          keyboardType: kb,
          maxLines: lines,
          style: TextStyle(fontSize: 13, fontFamily: 'Poppins', color: t.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: t.textMuted,
              fontFamily: 'Poppins',
              fontSize: 13,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            filled: true,
            fillColor: t.surface,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: t.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: kPrimary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Form Dropdown ────────────────────────────────────────────────────────────
class _Dropdown extends StatelessWidget {
  final String label, value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  const _Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            fontFamily: 'Poppins',
            color: t.textSecond,
          ),
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          initialValue: value,
          dropdownColor: t.surface,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            filled: true,
            fillColor: t.surface,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: t.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: kPrimary, width: 1.5),
            ),
          ),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: t.textMuted,
            size: 20,
          ),
          style: TextStyle(fontSize: 13, fontFamily: 'Poppins', color: t.text),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

// ─── Stat Card ────────────────────────────────────────────────────────────────
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color iconBg, iconColor;
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.iconBg,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              color: t.text,
              height: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: t.textMuted,
              fontFamily: 'Poppins',
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Item Card ────────────────────────────────────────────────────────────────
class _ItemCard extends StatefulWidget {
  final ItemModel item;
  const _ItemCard({required this.item});

  @override
  State<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<_ItemCard> {
  late bool _isAvailable;
  final _itemService = ItemService();
  bool _toggling = false;

  @override
  void initState() {
    super.initState();
    _isAvailable = widget.item.isAvailable;
  }

  Future<void> _toggle(bool newValue) async {
    if (_toggling) return;
    setState(() {
      _isAvailable = newValue;
      _toggling = true;
    });
    try {
      await _itemService.updateAvailability(widget.item.firebaseKey, newValue);
    } catch (e) {
      setState(() => _isAvailable = !newValue);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update: $e')));
      }
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  Future<void> _handleDelete() async {
    final t = Tk.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: t.surface,
        title: Text(
          'Delete Item?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFamily: 'Poppins',
            color: t.text,
          ),
        ),
        content: Text(
          'Are you sure you want to delete "${widget.item.name}"? This action cannot be undone.',
          style: TextStyle(
            fontSize: 13,
            fontFamily: 'Poppins',
            color: t.textSecond,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(
                fontSize: 13,
                fontFamily: 'Poppins',
                color: t.textMuted,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: kRed,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Delete',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFamily: 'Poppins',
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _itemService.deleteItem(widget.item.firebaseKey);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('"${widget.item.name}" deleted successfully'),
              backgroundColor: kRed,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete item: $e'),
              backgroundColor: kRed,
            ),
          );
        }
      }
    }
  }

  void _handleEdit() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditItemSheet(item: widget.item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final cs = _catStyle(context, widget.item.category);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          hoverColor: t.bg,
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: t.slate100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        widget.item.icon,
                        color: t.textSecond,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.item.name,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins',
                              color: t.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _Badge(
                            label: widget.item.category,
                            bg: cs.bg,
                            text: cs.text,
                            border: cs.bg,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: t.slate200),
                const SizedBox(height: 12),
                // ── Row 1: Price / MRP / Stock ──
                Row(
                  children: [
                    _DataCell(
                      label: 'Selling Price',
                      value: '₹${widget.item.price.toStringAsFixed(0)}',
                      valueColor: kPrimary,
                    ),
                    if (widget.item.mrp > 0) ...[
                      const SizedBox(width: 16),
                      _DataCell(
                        label: 'MRP',
                        value: '₹${widget.item.mrp.toStringAsFixed(0)}',
                        strikethrough: true,
                      ),
                    ],
                    const SizedBox(width: 16),
                    _DataCell(
                      label: 'Stock',
                      value: '${widget.item.stock} left',
                      valueColor: widget.item.stock == 0
                          ? kRed
                          : widget.item.stock <= 5
                          ? kAmber
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // ── Row 2: Toggle / Edit / Delete ──
                Row(
                  children: [
                    // ── Toggle ──
                    GestureDetector(
                      onTap: _toggling ? null : () => _toggle(!_isAvailable),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeInOut,
                        width: 56,
                        height: 26,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: _isAvailable ? kGreen : t.slate200,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Stack(
                          children: [
                            AnimatedAlign(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeInOut,
                              alignment: _isAvailable
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black12,
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Center(
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  if (_isAvailable) ...[
                                    const SizedBox(width: 4),
                                    const Text(
                                      'ON',
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        fontFamily: 'Poppins',
                                      ),
                                    ),
                                    const Spacer(),
                                  ] else ...[
                                    const Spacer(),
                                    Text(
                                      'OFF',
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w700,
                                        color: t.textMuted,
                                        fontFamily: 'Poppins',
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    _ActionBtn(
                      label: 'Edit',
                      icon: Icons.edit_outlined,
                      fg: kPrimary,
                      bg: t.primaryLight,
                      onTap: _handleEdit,
                    ),
                    const SizedBox(width: 8),
                    _ActionBtn(
                      label: 'Delete',
                      icon: Icons.delete_outline,
                      fg: kRed,
                      bg: t.redBg,
                      onTap: _handleDelete,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DataCell extends StatelessWidget {
  final String label, value;
  final Color? valueColor;
  final bool strikethrough;
  const _DataCell({
    required this.label,
    required this.value,
    this.valueColor,
    this.strikethrough = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: t.textMuted,
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            fontFamily: 'Poppins',
            color: valueColor ?? t.text,
            decoration: strikethrough ? TextDecoration.lineThrough : null,
            decorationColor: t.textMuted,
          ),
        ),
      ],
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color fg, bg;
  final VoidCallback onTap;
  const _ActionBtn({
    required this.label,
    required this.icon,
    required this.fg,
    required this.bg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: 'Poppins',
              color: fg,
            ),
          ),
        ],
      ),
    ),
  );
}

// ─── Filter Select Box ────────────────────────────────────────────────────────
class _SelectBox extends StatelessWidget {
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  const _SelectBox({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          dropdownColor: t.surface,
          style: TextStyle(fontSize: 12, fontFamily: 'Poppins', color: t.text),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: t.textMuted,
            size: 18,
          ),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

// ─── Real-Time Import Progress Dialog ──────────────────────────────────────────
class _ImportProgressDialog extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final ItemService itemService;

  const _ImportProgressDialog({
    required this.items,
    required this.itemService,
  });

  @override
  State<_ImportProgressDialog> createState() => _ImportProgressDialogState();
}

class _ImportProgressDialogState extends State<_ImportProgressDialog> {
  int _loaded = 0;
  int _total = 0;
  bool _isFinished = false;
  bool _hasError = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _total = widget.items.length;
    _startImport();
  }

  Future<void> _startImport() async {
    try {
      final count = await widget.itemService.addItemsBulk(
        widget.items,
        onProgress: (loaded, total) {
          if (mounted) {
            setState(() {
              _loaded = loaded;
              _total = total;
            });
          }
        },
      );

      if (!mounted) return;
      setState(() {
        _isFinished = true;
      });

      await Future.delayed(const Duration(milliseconds: 1500));
      if (mounted) {
        Navigator.pop(context, count);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMsg = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final leftOut = (_total - _loaded).clamp(0, _total);
    final pct = _total > 0 ? (_loaded / _total).clamp(0.0, 1.0) : 0.0;
    final pctText = '${(pct * 100).toInt()}%';

    return PopScope(
      canPop: false,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: t.surface,
        elevation: 10,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isFinished)
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded, color: Colors.white, size: 34),
                )
              else if (_hasError)
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    color: kRed,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.error_outline_rounded, color: Colors.white, size: 34),
                )
              else
                SizedBox(
                  width: 48,
                  height: 48,
                  child: CircularProgressIndicator(
                    value: pct > 0 ? pct : null,
                    strokeWidth: 4,
                    color: kPrimary,
                    backgroundColor: t.slate200,
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                _isFinished
                    ? 'Import Completed!'
                    : (_hasError ? 'Import Failed' : 'Loading Items into Catalog...'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Poppins',
                  color: t.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _isFinished
                    ? 'All $_loaded items have been successfully added.'
                    : (_hasError
                        ? (_errorMsg ?? 'An error occurred')
                        : 'Please wait, do not close or exit the app.'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'Poppins',
                  color: t.textSecond,
                ),
              ),
              const SizedBox(height: 20),
              if (!_hasError) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 10,
                    color: _isFinished ? Colors.green : kPrimary,
                    backgroundColor: t.slate200,
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    pctText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Poppins',
                      color: kPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Expanded(
                    child: _statBox(
                      context: context,
                      label: 'Total Items',
                      value: '$_total',
                      color: kPrimary,
                      bg: t.primaryLight,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _statBox(
                      context: context,
                      label: 'Items Loaded',
                      value: '$_loaded',
                      color: Colors.green,
                      bg: Colors.green.withOpacity(0.1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _statBox(
                      context: context,
                      label: 'Left Out',
                      value: '$leftOut',
                      color: kRed,
                      bg: t.redBg,
                    ),
                  ),
                ],
              ),
              if (_hasError) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, 0),
                    style: ElevatedButton.styleFrom(backgroundColor: kRed),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _statBox({
    required BuildContext context,
    required String label,
    required String value,
    required Color color,
    required Color bg,
  }) {
    final t = Tk.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              fontFamily: 'Poppins',
              color: t.textSecond,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Import File Sheet ────────────────────────────────────────────────────────
/// Supported file formats: .csv  |  .xlsx / .xls (via csv fallback if needed)
/// Expected columns (case-insensitive, any order):
///   name  |  category  |  price
class _ImportFileSheet extends StatefulWidget {
  const _ImportFileSheet();
  @override
  State<_ImportFileSheet> createState() => _ImportFileSheetState();
}

class _ImportFileSheetState extends State<_ImportFileSheet> {
  final _itemService = ItemService();

  // State
  bool _loading = false;
  bool _uploading = false;
  String? _fileName;
  String? _error;

  // Parsed data
  List<String> _headers = [];
  List<Map<String, dynamic>> _rows = [];

  // Column mapping (header index → field)
  int? _nameCol;
  int? _categoryCol;
  int? _mrpCol;
  int? _priceCol;
  int? _stockCol;
  int? _barcodeCol;
  // ── PDF Text Table Parser ──────────────────────────────────────────────────
  List<List<dynamic>> _parsePdfTable(Uint8List bytes) {
    final List<String> rawTokens = [];
    final contentStr = utf8.decode(bytes, allowMalformed: true);

    // Extract literal text strings (...) Tj or (...) TJ
    final RegExp textPattern = RegExp(r'\(([^)]+)\)\s*T[jJ]');
    for (final m in textPattern.allMatches(contentStr)) {
      final str = m.group(1)?.trim();
      if (str != null && str.isNotEmpty) {
        rawTokens.add(str);
      }
    }

    // Decompress stream blocks
    final RegExp streamPattern = RegExp(r'stream\r?\n([\s\S]*?)\r?\nendstream');
    for (final m in streamPattern.allMatches(contentStr)) {
      final rawStream = m.group(1);
      if (rawStream != null) {
        try {
          final streamBytes = Uint8List.fromList(rawStream.codeUnits);
          final decompressed = zlib.decode(streamBytes);
          final decStr = utf8.decode(decompressed, allowMalformed: true);
          for (final tm in textPattern.allMatches(decStr)) {
            final str = tm.group(1)?.trim();
            if (str != null && str.isNotEmpty) {
              rawTokens.add(str);
            }
          }
        } catch (_) {}
      }
    }

    if (rawTokens.isEmpty) {
      final RegExp wordsPattern = RegExp(r'[A-Za-z0-9\.\-\_\s\/]{2,}');
      for (final m in wordsPattern.allMatches(contentStr)) {
        final w = m.group(0)?.trim();
        if (w != null && w.length >= 2 && !w.startsWith('%PDF')) {
          rawTokens.add(w);
        }
      }
    }

    // 1. Locate header start index
    int headerStart = -1;
    for (int i = 0; i < rawTokens.length; i++) {
      final t = rawTokens[i].toLowerCase();
      if (t.contains('item code') ||
          t.contains('item name') ||
          (t.contains('item') && i + 1 < rawTokens.length && rawTokens[i + 1].toLowerCase().contains('name'))) {
        headerStart = i;
        break;
      }
    }

    if (headerStart == -1) {
      for (int i = 0; i < rawTokens.length; i++) {
        final t = rawTokens[i].toLowerCase();
        if (t == 'item' || t == 'name' || t.contains('qty') || t.contains('code')) {
          headerStart = i;
          break;
        }
      }
    }

    if (headerStart == -1) headerStart = 0;

    // Collect header row items until first data row starts
    final List<String> headerRow = [];
    int dataStartIdx = headerStart;

    for (int i = headerStart; i < rawTokens.length; i++) {
      final token = rawTokens[i];
      final lower = token.toLowerCase();
      if (i > headerStart &&
          headerRow.length >= 3 &&
          RegExp(r'^\d{1,6}$').hasMatch(token) &&
          !lower.contains('item') &&
          !lower.contains('code') &&
          !lower.contains('name') &&
          !lower.contains('qty') &&
          !lower.contains('date') &&
          !lower.contains('sale') &&
          !lower.contains('brand') &&
          !lower.contains('bar')) {
        dataStartIdx = i;
        break;
      }
      headerRow.add(token);
    }

    final int expectedCols = headerRow.isNotEmpty ? headerRow.length : 8;
    final List<List<dynamic>> table = [headerRow];

    // Build data rows
    List<dynamic> currentRow = [];
    for (int i = dataStartIdx; i < rawTokens.length; i++) {
      final token = rawTokens[i];
      final lower = token.toLowerCase();

      // Skip report header/footer metadata
      if (lower.contains('report run') ||
          lower.contains('stock movement') ||
          lower.contains('page ') ||
          lower == 'report') {
        continue;
      }

      bool isNewRowStart = currentRow.length >= (expectedCols - 2) && RegExp(r'^\d{1,5}$').hasMatch(token);

      if (isNewRowStart && currentRow.isNotEmpty) {
        table.add(currentRow);
        currentRow = [token];
      } else {
        currentRow.add(token);
      }
    }
    if (currentRow.isNotEmpty) {
      table.add(currentRow);
    }

    return table;
  }

  // ── File picking ────────────────────────────────────────────────────────────
  Future<void> _pickFile() async {
    setState(() {
      _loading = true;
      _error = null;
      _headers = [];
      _rows = [];
      _nameCol = null;
      _categoryCol = null;
      _mrpCol = null;
      _priceCol = null;
      _stockCol = null;
      _barcodeCol = null;
    });

    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'xls', 'pdf'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) {
        setState(() => _loading = false);
        return;
      }

      final file = result.files.first;
      final bytes = file.bytes;
      if (bytes == null) {
        setState(() {
          _loading = false;
          _error = 'Could not read file bytes.';
        });
        return;
      }

      _fileName = file.name;
      final ext = file.extension?.toLowerCase() ?? '';

      List<List<dynamic>> table;

      if (ext == 'csv') {
        // ── CSV: decode as utf8 then parse ──────────────────────────────────
        final content = utf8.decode(bytes, allowMalformed: true);
        table = const CsvToListConverter(eol: '\n').convert(content);
      } else if (ext == 'pdf') {
        // ── PDF: extract text streams into table rows ───────────────────────
        table = _parsePdfTable(bytes);
      } else {
        // ── XLSX / XLS: use excel package ───────────────────────────────────
        final workbook = xl.Excel.decodeBytes(bytes);
        final sheetName = workbook.tables.keys.first;
        final sheet = workbook.tables[sheetName]!;

        table = sheet.rows
            .map((row) {
              return row.map((cell) {
                final v = cell?.value;
                if (v == null) return '';
                if (v is xl.TextCellValue) return v.value.toString();
                if (v is xl.IntCellValue) return v.value.toString();
                if (v is xl.DoubleCellValue) return v.value.toString();
                if (v is xl.BoolCellValue) return v.value.toString();
                return v.toString();
              }).toList();
            })
            .where(
              (row) => row.any((cell) => cell.toString().trim().isNotEmpty),
            )
            .toList();
      }

      if (table.isEmpty) {
        setState(() {
          _loading = false;
          _error = 'The file appears to be empty.';
        });
        return;
      }

      // ── Intelligent Header Row Detection ──
      // Find the first row in table containing header keywords (handles reports with top title lines)
      int headerRowIndex = 0;
      for (int r = 0; r < table.length && r < 10; r++) {
        final rowStr = table[r].map((e) => e.toString().toLowerCase()).join(' ');
        if (rowStr.contains('item') ||
            rowStr.contains('name') ||
            rowStr.contains('code') ||
            rowStr.contains('qty') ||
            rowStr.contains('stock') ||
            rowStr.contains('price') ||
            rowStr.contains('category')) {
          headerRowIndex = r;
          break;
        }
      }

      // Normalize headers (clean line breaks and extra whitespace)
      final allHeaders = table[headerRowIndex].map((e) {
        final str = e.toString().replaceAll(RegExp(r'[\r\n]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
        return str.isEmpty ? 'Unlabeled' : str;
      }).toList();

      final dataRows = table.skip(headerRowIndex + 1).where((r) => r.isNotEmpty).toList();

      // Auto-detect column mapping
      int? nameIdx, catIdx, mrpIdx, priceIdx, stockIdx, barcodeIdx;

      for (int i = 0; i < allHeaders.length; i++) {
        final h = allHeaders[i].toLowerCase().trim();

        // 1. Name Column: MUST contain 'name', 'product', 'desc', or 'title' FIRST.
        // Avoid matching 'item code' as item name!
        if (nameIdx == null &&
            (h.contains('name') ||
                h.contains('product') ||
                h.contains('desc') ||
                h.contains('title'))) {
          nameIdx = i;
        }

        // 2. Barcode / Item Code Column
        if (barcodeIdx == null &&
            (h.contains('barcode') ||
                h.contains('bar code') ||
                h.contains('item code') ||
                h.contains('sku') ||
                h.contains('ean') ||
                h.contains('upc'))) {
          barcodeIdx = i;
        }

        // 3. Category Column
        if (catIdx == null &&
            (h.contains('cat') ||
                h.contains('type') ||
                h.contains('group'))) {
          catIdx = i;
        }

        // 4. MRP Column
        if (mrpIdx == null && (h == 'mrp' || h.contains('mrp'))) {
          mrpIdx = i;
        }

        // 5. Price Column
        if (priceIdx == null &&
            (h.contains('sell') ||
                h.contains('price') ||
                h.contains('rate') ||
                h.contains('cost') ||
                h.contains('amount'))) {
          priceIdx = i;
        }

        // 6. Stock Column
        if (stockIdx == null &&
            (h.contains('stock') ||
                h.contains('qty') ||
                h.contains('quantity') ||
                h.contains('count') ||
                h.contains('units') ||
                h.contains('sold') ||
                h.contains('balance'))) {
          stockIdx = i;
        }
      }

      // Fallback for nameIdx if no column with 'name' was found
      if (nameIdx == null) {
        for (int i = 0; i < allHeaders.length; i++) {
          final h = allHeaders[i].toLowerCase().trim();
          if (h.contains('particular') ||
              h.contains('detail') ||
              h.contains('good') ||
              h.contains('article') ||
              (h.contains('item') && !h.contains('code'))) {
            nameIdx = i;
            break;
          }
        }
      }
      // Absolute fallback: default to column 1 (or 0 if only 1 column) so name is NEVER null
      nameIdx ??= (allHeaders.length > 1 ? 1 : 0);

      // Rows keyed by allHeaders
      final rows = dataRows.map((row) {
        final m = <String, dynamic>{};
        for (int i = 0; i < allHeaders.length; i++) {
          m[allHeaders[i]] = i < row.length ? row[i] : '';
        }
        return m;
      }).toList();

      setState(() {
        _loading = false;
        _headers = allHeaders;
        _rows = rows;
        _nameCol = nameIdx;
        _categoryCol = catIdx;
        _mrpCol = mrpIdx;
        _priceCol = priceIdx;
        _stockCol = stockIdx;
        _barcodeCol = barcodeIdx;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to parse file: $e';
      });
    }
  }

  // ── Column mapping helper ────────────────────────────────────────────────────
  Widget _columnDropdown({
    required String label,
    required int? value,
    required ValueChanged<int?> onChanged,
  }) {
    final t = Tk.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            fontFamily: 'Poppins',
            color: t.textSecond,
          ),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<int>(
          initialValue: (value != null && value >= 0 && value < _headers.length) ? value : null,
          hint: Text(
            'Select column',
            style: TextStyle(
              fontSize: 12,
              fontFamily: 'Poppins',
              color: t.textMuted,
            ),
          ),
          dropdownColor: t.surface,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 9,
            ),
            filled: true,
            fillColor: t.surface,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: t.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: kPrimary, width: 1.5),
            ),
          ),
          style: TextStyle(fontSize: 12, fontFamily: 'Poppins', color: t.text),
          items: [
            const DropdownMenuItem<int>(
              value: null,
              child: Text('-- None / Skip --', style: TextStyle(color: Colors.grey)),
            ),
            ...List.generate(
              _headers.length,
              (i) => DropdownMenuItem(value: i, child: Text(_headers[i])),
            ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }

  // ── Upload to Firebase ───────────────────────────────────────────────────────
  Future<void> _handleUpload() async {
    final mapped = <Map<String, dynamic>>[];
    for (final row in _rows) {
      String name = (_nameCol != null && _nameCol! < _headers.length)
          ? (row[_headers[_nameCol!]]?.toString().trim() ?? '')
          : '';

      if (name.isEmpty) {
        for (final entry in row.values) {
          final v = entry.toString().trim();
          if (v.isNotEmpty && !RegExp(r'^\d+$').hasMatch(v)) {
            name = v;
            break;
          }
        }
      }
      if (name.isEmpty) continue;

      String category = 'Grocery';
      if (_categoryCol != null) {
        final raw = row[_headers[_categoryCol!]]?.toString().trim() ?? '';
        if (raw.isNotEmpty) {
          final match = kAddCategories.firstWhere(
            (c) => c.toLowerCase() == raw.toLowerCase(),
            orElse: () => 'Grocery',
          );
          category = match;
        }
      }

      double price = 0.0;
      if (_priceCol != null) {
        final rawPrice = row[_headers[_priceCol!]]?.toString().replaceAll(',', '').trim() ?? '';
        price = double.tryParse(rawPrice) ?? 0.0;
      }

      double mrp = 0.0;
      if (_mrpCol != null) {
        final rawMrp = row[_headers[_mrpCol!]]?.toString().replaceAll(',', '').trim() ?? '';
        mrp = double.tryParse(rawMrp) ?? 0.0;
      }

      int stock = 0;
      if (_stockCol != null) {
        final rawStock = row[_headers[_stockCol!]]?.toString().replaceAll(',', '').trim() ?? '';
        final doubleVal = double.tryParse(rawStock) ?? 0.0;
        stock = doubleVal > 0 && doubleVal < 1 ? 1 : doubleVal.round();
      }

      String barcode = '';
      if (_barcodeCol != null) {
        barcode = row[_headers[_barcodeCol!]]?.toString().trim() ?? '';
      }

      mapped.add({
        'name': name,
        'category': category,
        'price': price > 0 ? price : mrp,
        'mrp': mrp,
        'stock': stock,
        'barcode': barcode,
      });
    }

    if (mapped.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No valid items found to import.')),
      );
      return;
    }

    // 1. Pop bottom import sheet
    Navigator.pop(context);

    // 2. Launch non-dismissible modal progress dialog with live 3-card stats
    final count = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _ImportProgressDialog(
        items: mapped,
        itemService: _itemService,
      ),
    );

    if (count != null && count > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$count item${count == 1 ? '' : 's'} imported successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 32,
              height: 3,
              decoration: BoxDecoration(
                color: t.slate200,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
            child: Row(
              children: [
                Text(
                  'Import from File',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                    color: t.text,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.close, size: 18, color: t.textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: t.border),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Format hint ──
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.primaryLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: kPrimary.withOpacity(0.2)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 16, color: kPrimary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Supported: .csv, .xlsx, .xls\n'
                            '• Auto-detects Name, Stock, Category, Price & Barcodes\n'
                            '• If you have a PDF report, save/export it as Excel (.xlsx) or CSV first',
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'Poppins',
                              color: kPrimary,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Pick file button ──
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : _pickFile,
                      icon: _loading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: kPrimary,
                              ),
                            )
                          : const Icon(
                              Icons.upload_file_outlined,
                              size: 16,
                              color: kPrimary,
                            ),
                      label: Text(
                        _fileName ?? 'Choose File (CSV / Excel)',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Poppins',
                          color: kPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        side: const BorderSide(color: kPrimary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),

                  // ── Error ──
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: kRed,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],

                  // ── Column mapping + preview ──
                  if (_headers.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Map Columns',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                        color: t.text,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _columnDropdown(
                      label: 'Item Name *',
                      value: _nameCol,
                      onChanged: (v) => setState(() => _nameCol = v),
                    ),
                    const SizedBox(height: 10),
                    _columnDropdown(
                      label: 'Category',
                      value: _categoryCol,
                      onChanged: (v) => setState(() => _categoryCol = v),
                    ),
                    const SizedBox(height: 10),
                    _columnDropdown(
                      label: 'MRP (₹)',
                      value: _mrpCol,
                      onChanged: (v) => setState(() => _mrpCol = v),
                    ),
                    const SizedBox(height: 10),
                    _columnDropdown(
                      label: 'Selling Price (₹)',
                      value: _priceCol,
                      onChanged: (v) => setState(() => _priceCol = v),
                    ),
                    const SizedBox(height: 10),
                    _columnDropdown(
                      label: 'Stock / Qty Left',
                      value: _stockCol,
                      onChanged: (v) => setState(() => _stockCol = v),
                    ),
                    const SizedBox(height: 10),
                    _columnDropdown(
                      label: 'Barcode / Item Code',
                      value: _barcodeCol,
                      onChanged: (v) => setState(() => _barcodeCol = v),
                    ),
                    const SizedBox(height: 18),

                    // ── Preview table ──
                    Text(
                      'Preview (first 5 rows)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                        color: t.text,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: t.border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowHeight: 36,
                            dataRowMinHeight: 32,
                            dataRowMaxHeight: 40,
                            columnSpacing: 16,
                            headingRowColor: WidgetStateProperty.all(
                              t.slate100,
                            ),
                            columns: _headers
                                .map(
                                  (h) => DataColumn(
                                    label: Text(
                                      h,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        fontFamily: 'Poppins',
                                        color: t.textSecond,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                            rows: _rows.take(5).map((row) {
                              return DataRow(
                                cells: _headers.map((h) {
                                  return DataCell(
                                    Text(
                                      row[h]?.toString() ?? '',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontFamily: 'Poppins',
                                        color: t.text,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_rows.length} row${_rows.length == 1 ? '' : 's'} total',
                      style: TextStyle(
                        fontSize: 11,
                        color: t.textMuted,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // ── Action buttons ──
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(color: t.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins',
                              color: t.textSecond,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: _uploading
                              ? null
                              : (_rows.isEmpty ? _pickFile : _handleUpload),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kPrimary,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: kPrimary.withOpacity(0.6),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: _uploading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  _rows.isEmpty
                                      ? 'Choose File'
                                      : 'Import (${_rows.length} items)',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Edit Item Sheet ────────────────────────────────────────────────────────────
class _EditItemSheet extends StatefulWidget {
  final ItemModel item;
  const _EditItemSheet({required this.item});

  @override
  State<_EditItemSheet> createState() => _EditItemSheetState();
}

class _EditItemSheetState extends State<_EditItemSheet> {
  late int _iconIdx;
  late String _cat;
  late TextEditingController _name;
  late TextEditingController _price;
  late TextEditingController _mrp;
  late TextEditingController _stock;
  late TextEditingController _barcode;
  final _itemService = ItemService();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _iconIdx = kIconOptions.indexWhere(
      (icon) => icon.codePoint == widget.item.icon.codePoint,
    );
    if (_iconIdx < 0) _iconIdx = 0;

    _cat = kAddCategories.contains(widget.item.category)
        ? widget.item.category
        : 'Grocery';

    _name = TextEditingController(text: widget.item.name);
    _price = TextEditingController(
      text: widget.item.price > 0 ? widget.item.price.toStringAsFixed(0) : '',
    );
    _mrp = TextEditingController(
      text: widget.item.mrp > 0 ? widget.item.mrp.toStringAsFixed(0) : '',
    );
    _stock = TextEditingController(text: widget.item.stock.toString());
    _barcode = TextEditingController(text: widget.item.barcode);
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _mrp.dispose();
    _stock.dispose();
    _barcode.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an item name')),
      );
      return;
    }

    final price = double.tryParse(_price.text);
    if (price == null || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid price')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await _itemService.updateItem(
        firebaseKey: widget.item.firebaseKey,
        name: _name.text.trim(),
        category: _cat,
        price: price,
        mrp: double.tryParse(_mrp.text.trim()) ?? 0,
        stock: int.tryParse(_stock.text.trim()) ?? 0,
        barcode: _barcode.text.trim(),
        icon: kIconOptions[_iconIdx],
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Item updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update item: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 32,
              height: 3,
              decoration: BoxDecoration(
                color: t.slate200,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
            child: Row(
              children: [
                Text(
                  'Edit Item',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                    color: t.text,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.close, size: 18, color: t.textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: t.border),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Field(
                    label: 'Item Name',
                    hint: 'e.g. Fortune Oil 1L',
                    ctrl: _name,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Dropdown(
                          label: 'Category',
                          value: _cat,
                          items: kAddCategories,
                          onChanged: (v) => setState(() => _cat = v!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Field(
                          label: 'Stock Quantity',
                          hint: '0',
                          kb: TextInputType.number,
                          ctrl: _stock,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Field(
                          label: 'Selling Price (₹)',
                          hint: '0.00',
                          kb: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          ctrl: _price,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Field(
                          label: 'MRP (₹)',
                          hint: '0.00',
                          kb: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          ctrl: _mrp,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Field(
                    label: 'Barcode / Item Code',
                    hint: 'Optional barcode',
                    ctrl: _barcode,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Icon',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'Poppins',
                      color: t.textSecond,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(kIconOptions.length, (i) {
                      final sel = _iconIdx == i;
                      return GestureDetector(
                        onTap: () => setState(() => _iconIdx = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: sel ? t.primaryLight : t.bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: sel ? kPrimary : t.border,
                              width: sel ? 1.5 : 1,
                            ),
                          ),
                          child: Icon(
                            kIconOptions[i],
                            size: 18,
                            color: sel ? kPrimary : t.textMuted,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _handleSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Save Changes',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Poppins',
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Add Item Sheet ────────────────────────────────────────────────────────────
class _AddItemSheet extends StatefulWidget {
  const _AddItemSheet();
  @override
  State<_AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<_AddItemSheet> {
  int _iconIdx = 0;
  String _cat = 'Grocery', _unit = 'KG';
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _mrp = TextEditingController();
  final _stock = TextEditingController();
  final _desc = TextEditingController();
  final _itemService = ItemService();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _mrp.dispose();
    _stock.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an item name')),
      );
      return;
    }

    final price = double.tryParse(_price.text);
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid price')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await _itemService.addItem(
        name: _name.text.trim(),
        category: _cat,
        price: price,
        mrp: double.tryParse(_mrp.text.trim()) ?? 0,
        icon: kIconOptions[_iconIdx],
        stock: int.tryParse(_stock.text.trim()) ?? 0,
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Item added successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 32,
              height: 3,
              decoration: BoxDecoration(
                color: t.slate200,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
            child: Row(
              children: [
                Text(
                  'Add New Item',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                    color: t.text,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.close, size: 18, color: t.textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: t.border),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Choose Icon',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'Poppins',
                      color: t.textSecond,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(kIconOptions.length, (i) {
                      final sel = _iconIdx == i;
                      return GestureDetector(
                        onTap: () => setState(() => _iconIdx = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: sel ? t.primaryLight : t.slate100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: sel ? kPrimary : t.slate200,
                              width: sel ? 1.5 : 1,
                            ),
                          ),
                          child: Icon(
                            kIconOptions[i],
                            size: 18,
                            color: sel ? kPrimary : t.textMuted,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 18),
                  _Field(
                    label: 'Item Name',
                    hint: 'e.g. Basmati Rice 1Kg',
                    ctrl: _name,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _Dropdown(
                          label: 'Category',
                          value: _cat,
                          items: kAddCategories,
                          onChanged: (v) => setState(() => _cat = v!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Field(
                          label: 'Stock (qty)',
                          hint: '0',
                          ctrl: _stock,
                          kb: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _Field(
                          label: 'MRP (₹)',
                          hint: '0.00',
                          ctrl: _mrp,
                          kb: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Field(
                          label: 'Selling Price (₹)',
                          hint: '0.00',
                          ctrl: _price,
                          kb: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    label: 'Description (optional)',
                    hint: 'Brief description...',
                    ctrl: _desc,
                    lines: 3,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(color: t.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins',
                              color: t.textSecond,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _handleSubmit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kPrimary,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: kPrimary.withOpacity(0.6),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Add Item',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Main Page ────────────────────────────────────────────────────────────────
class DashboardItemPage extends StatefulWidget {
  const DashboardItemPage({super.key});
  @override
  State<DashboardItemPage> createState() => _DashboardItemPageState();
}

class _DashboardItemPageState extends State<DashboardItemPage> {
  final int _navIdx = 1;
  String _search = '', _cat = 'All Categories', _stock = 'All Stock';
  final String _drawerNav = 'items';
  final _itemService = ItemService();

  List<ItemModel> _applyFilters(List<ItemModel> all) {
    return all.where((item) {
      if (_search.isNotEmpty &&
          !item.name.toLowerCase().contains(_search.toLowerCase())) {
        return false;
      }
      if (_cat != 'All Categories' && item.category != _cat) return false;
      return true;
    }).toList();
  }

  void _openAdd() => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _AddItemSheet(),
  );

  void _openImport() => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _ImportFileSheet(),
  );

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: t.bg,
      appBar: _buildAppBar(context),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, mq.padding.bottom + 72),
              sliver: SliverToBoxAdapter(
                child: StreamBuilder<List<ItemModel>>(
                  stream: _itemService.getItemsStream(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(
                          child: CircularProgressIndicator(color: kPrimary),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'Error: ${snapshot.error}',
                          style: const TextStyle(
                            color: Colors.red,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      );
                    }
                    final allItems = snapshot.data ?? [];
                    final items = _applyFilters(allItems);
                    final total = allItems.length;
                    final cats = allItems.map((i) => i.category).toSet().length;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Page heading ──
                        Text(
                          'Item Management',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Poppins',
                            color: t.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Track and manage your store inventory',
                          style: TextStyle(
                            fontSize: 13,
                            color: t.textMuted,
                            fontFamily: 'Poppins',
                          ),
                        ),
                        const SizedBox(height: 20),

                        // ── Stat Cards ──
                        GridView.count(
                          crossAxisCount: w > 500 ? 4 : 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: w > 500 ? 1.4 : 1.5,
                          children: [
                            _StatCard(
                              icon: Icons.inventory_2_outlined,
                              label: 'Total Items',
                              value: '$total',
                              iconBg: t.primaryLight,
                              iconColor: kPrimary,
                            ),
                            _StatCard(
                              icon: Icons.local_offer_outlined,
                              label: 'Categories',
                              value: '$cats',
                              iconBg: isDark
                                  ? const Color(0xFF2A1F4A)
                                  : const Color(0xFFF5F3FF),
                              iconColor: const Color(0xFF7C3AED),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // ── Toolbar ──
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: t.border),
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                height: 40,
                                child: TextField(
                                  onChanged: (v) => setState(() => _search = v),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontFamily: 'Poppins',
                                    color: t.text,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Search items...',
                                    hintStyle: TextStyle(
                                      color: t.textMuted,
                                      fontFamily: 'Poppins',
                                      fontSize: 13,
                                    ),
                                    prefixIcon: Icon(
                                      Icons.search,
                                      color: t.textMuted,
                                      size: 18,
                                    ),
                                    suffixIcon: _search.isNotEmpty
                                        ? IconButton(
                                            icon: Icon(
                                              Icons.close,
                                              size: 15,
                                              color: t.textMuted,
                                            ),
                                            onPressed: () =>
                                                setState(() => _search = ''),
                                          )
                                        : null,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    filled: true,
                                    fillColor: t.bg,
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(color: t.border),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: kPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _SelectBox(
                                      value: _cat,
                                      items: kCategories,
                                      onChanged: (v) =>
                                          setState(() => _cat = v!),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: 40,
                                    child: OutlinedButton.icon(
                                      onPressed: _openImport,
                                      icon: const Icon(
                                        Icons.upload_file_outlined,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Import',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          fontFamily: 'Poppins',
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: kPrimary,
                                        side: const BorderSide(color: kPrimary),
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  SizedBox(
                                    height: 40,
                                    child: ElevatedButton.icon(
                                      onPressed: _openAdd,
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text(
                                        'Add Item',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          fontFamily: 'Poppins',
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: kPrimary,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // ── Results label ──
                        Row(
                          children: [
                            Text(
                              '${items.length} item${items.length == 1 ? '' : 's'} found',
                              style: TextStyle(
                                fontSize: 12,
                                color: t.textMuted,
                                fontFamily: 'Poppins',
                              ),
                            ),
                            const Spacer(),
                            if (_search.isNotEmpty ||
                                _cat != 'All Categories' ||
                                _stock != 'All Stock')
                              GestureDetector(
                                onTap: () => setState(() {
                                  _search = '';
                                  _cat = 'All Categories';
                                  _stock = 'All Stock';
                                }),
                                child: const Text(
                                  'Clear filters',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: kPrimary,
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // ── Item list ──
                        if (items.isEmpty)
                          _buildEmpty(context)
                        else
                          ...items.map((item) => _ItemCard(item: item)),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(currentTab: NavTab.items),
    );
  }

  // ── AppBar ──────────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final t = Tk.of(context);
    return AppBar(
      backgroundColor: t.surface,
      foregroundColor: t.text,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(color: t.border, height: 1),
      ),
      title: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: kPrimary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: Colors.white,
              size: 15,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'VMART',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              color: t.text,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Icon(
            Icons.notifications_outlined,
            size: 20,
            color: t.textSecond,
          ),
          onPressed: () {},
        ),
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: CircleAvatar(
            radius: 14,
            backgroundColor: kPrimary,
            child: const Text(
              'SV',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontFamily: 'Poppins',
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Bottom Nav ───────────────────────────────────────────────────────────────

  // ── Empty State ──────────────────────────────────────────────────────────────
  Widget _buildEmpty(BuildContext context) {
    final t = Tk.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: t.slate100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.search_off_rounded,
                size: 32,
                color: t.textMuted,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No items found',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                fontFamily: 'Poppins',
                color: t.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Try adjusting your search or filters',
              style: TextStyle(
                fontSize: 12,
                color: t.textMuted,
                fontFamily: 'Poppins',
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: () => setState(() {
                _search = '';
                _cat = 'All Categories';
                _stock = 'All Stock';
              }),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: t.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
              ),
              child: Text(
                'Reset filters',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Poppins',
                  color: t.textSecond,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
