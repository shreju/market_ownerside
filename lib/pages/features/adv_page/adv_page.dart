import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:ownerside/pages/features/Order_page/order_backend/orders_backend.dart';
import 'package:ownerside/pages/features/adv_page/ads_backend/adv_backend.dart';
import 'package:shimmer/shimmer.dart';
import 'package:ownerside/pages/navigation/bottom_navigation.dart';
import 'package:ownerside/pages/sessions/user_session_provider.dart';
import 'package:ownerside/pages/themes/design_tokens.dart';
import 'package:provider/provider.dart';

class advpage extends StatefulWidget {
  final UserRole userRole;
  final bool isEmployeeFree;

  const advpage({
    super.key,
    required this.userRole,
    required this.isEmployeeFree,
  });

  @override
  State<advpage> createState() => _advpageState();
}

class _advpageState extends State<advpage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();
  Stream<List<AdModel>>? _adsStream;
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _discountController = TextEditingController();

  String _discountType = '%';
  String _adTarget = 'Store-wide';
  DateTime? _startDate;
  DateTime? _endDate;
  File? _pickedImage;
  bool _isSubmitting = false;

  // For edit mode
  String? _editingAdId;
  String? _existingBase64; // keep old image if not changed

  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  // Initialize stream after first build when ownerUid is available
  void _initStream(String ownerUid) {
    _adsStream ??= AdvService.ownerAdsStream(ownerUid); // ← only creates once
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  // ── Image picker ──
  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 800,
    );
    if (picked != null) setState(() => _pickedImage = File(picked.path));
  }

  // ── Date picker ──
  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final initial = isStart
        ? (_startDate ?? now)
        : (_endDate ?? (_startDate ?? now).add(const Duration(days: 1)));
    final first = isStart ? now : (_startDate ?? now);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(now.year + 2),
      builder: (ctx, child) => Theme(
        data: Theme.of(
          ctx,
        ).copyWith(colorScheme: ColorScheme.dark(primary: kPrimary)),
        child: child!,
      ),
    );

    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate != null && _endDate!.isBefore(_startDate!)) {
            _endDate = null;
          }
        } else {
          _endDate = picked;
        }
      });
    }
  }

  // ── Submit (create or update) ──
  void _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startDate == null || _endDate == null) {
      _showSnack('Please select both start and end dates');
      return;
    }
    if (_pickedImage == null && _existingBase64 == null) {
      _showSnack('Please upload a banner image');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final ownerUid = context.read<UserSession>().ownerUid;

      if (_editingAdId != null) {
        // ── Update existing ad ──
        String base64;
        if (_pickedImage != null) {
          final bytes = await _pickedImage!.readAsBytes();
          base64 = base64Encode(bytes);
        } else {
          base64 = _existingBase64!;
        }

        await AdvService.updateAd(
          ownerUid: ownerUid,
          adId: _editingAdId!,
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          discountValue: _discountController.text.trim(),
          discountType: _discountType,
          target: _adTarget,
          startDate: _startDate!,
          endDate: _endDate!,
          bannerBase64: base64,
        );
        _showSnack('Ad updated successfully!', success: true);
      } else {
        // ── Post new ad ──
        await AdvService.postAd(
          ownerUid: ownerUid,
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          discountValue: _discountController.text.trim(),
          discountType: _discountType,
          target: _adTarget,
          startDate: _startDate!,
          endDate: _endDate!,
          bannerImage: _pickedImage!,
        );
        _showSnack('Ad posted successfully!', success: true);
      }

      _resetForm();
      _tabController.animateTo(1); // go to history tab
    } catch (e) {
      _showSnack('Failed: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ── Load ad into form for editing ──
  void _startEdit(AdModel ad) {
    setState(() {
      _editingAdId = ad.id;
      _existingBase64 = ad.bannerBase64;
      _titleController.text = ad.title;
      _descController.text = ad.description;
      _discountController.text = ad.discountValue;
      _discountType = ad.discountType;
      _adTarget = ad.target;
      _startDate = DateTime.tryParse(ad.startDate);
      _endDate = DateTime.tryParse(ad.endDate);
      _pickedImage = null;
    });
    _tabController.animateTo(0); // go to create tab
  }

  // ── Delete ad ──
  void _deleteAd(AdModel ad, String ownerUid) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Delete Ad',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to delete "${ad.title}"?',
          style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: kPrimary, fontFamily: 'Poppins'),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.redAccent, fontFamily: 'Poppins'),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await AdvService.deleteAd(ownerUid, ad.id);
        _showSnack('Ad deleted', success: true);
      } catch (e) {
        _showSnack('Failed to delete: $e');
      }
    }
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _titleController.clear();
    _descController.clear();
    _discountController.clear();
    setState(() {
      _startDate = null;
      _endDate = null;
      _pickedImage = null;
      _discountType = '%';
      _adTarget = 'Store-wide';
      _editingAdId = null;
      _existingBase64 = null;
    });
  }

  void _showSnack(String msg, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontFamily: 'Poppins')),
        backgroundColor: success ? const Color(0xFF25D366) : Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final ownerUid = context.watch<UserSession>().ownerUid;

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.surface,
        elevation: 0,
        title: Text(
          _editingAdId != null ? 'Edit Ad' : 'Advertisements',
          style: tt.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        actions: [
          if (_editingAdId != null)
            TextButton(
              onPressed: _resetForm,
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: kPrimary,
                  fontFamily: 'Poppins',
                  fontSize: 12,
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(45),
          child: Column(
            children: [
              Divider(height: 1, color: t.border),
              TabBar(
                controller: _tabController,
                labelColor: kPrimary,
                unselectedLabelColor: t.textMuted,
                indicatorColor: kPrimary,
                labelStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                tabs: const [
                  Tab(text: 'Create Ad'),
                  Tab(text: 'Ad History'),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNav(currentTab: NavTab.advpage),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ── Tab 1: Create / Edit ──
          _buildCreateTab(t, tt, isDark, cardColor),

          // ── Tab 2: History ── ← replace _buildHistoryTab call with this
          _AdHistoryTab(
            ownerUid: ownerUid,
            t: t,
            tt: tt,
            isDark: isDark,
            cardColor: cardColor,
            onEdit: _startEdit,
            onDelete: _deleteAd,
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Tab 1 — Create / Edit form
  // ─────────────────────────────────────────────
  Widget _buildCreateTab(Tk t, TextTheme tt, bool isDark, Color cardColor) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_editingAdId != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: kPrimary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: kPrimary.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 14, color: kPrimary),
                    const SizedBox(width: 6),
                    Text(
                      'Editing existing ad',
                      style: TextStyle(
                        color: kPrimary,
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

            // ── Banner ──
            _sectionLabel('Banner Image', tt),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (_pickedImage != null || _existingBase64 != null)
                        ? kPrimary
                        : t.border,
                    width: (_pickedImage != null || _existingBase64 != null)
                        ? 1.5
                        : 1,
                  ),
                ),
                clipBehavior: Clip.hardEdge,
                child: _buildBannerPreview(t, tt),
              ),
            ),

            const SizedBox(height: 20),

            // ── Title ──
            _sectionLabel('Ad Title', tt),
            const SizedBox(height: 8),
            _inputField(
              controller: _titleController,
              hint: 'e.g. Weekend Mega Sale',
              isDark: isDark,
              cardColor: cardColor,
              t: t,
              tt: tt,
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Title is required' : null,
            ),

            const SizedBox(height: 16),

            // ── Description ──
            _sectionLabel('Description', tt),
            const SizedBox(height: 8),
            _inputField(
              controller: _descController,
              hint: 'e.g. Flat 30% off on all items this weekend only!',
              isDark: isDark,
              cardColor: cardColor,
              t: t,
              tt: tt,
              maxLines: 3,
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Description is required'
                  : null,
            ),

            const SizedBox(height: 16),

            // ── Discount ──
            _sectionLabel('Discount', tt),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.border),
                  ),
                  child: Row(
                    children: ['%', '₹'].map((type) {
                      final active = _discountType == type;
                      return GestureDetector(
                        onTap: () => setState(() => _discountType = type),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: active ? kPrimary : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            type,
                            style: TextStyle(
                              color: active ? Colors.white : t.textMuted,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Poppins',
                              fontSize: 13,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _inputField(
                    controller: _discountController,
                    hint: _discountType == '%' ? '0 – 100' : 'Amount in ₹',
                    isDark: isDark,
                    cardColor: cardColor,
                    t: t,
                    tt: tt,
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Enter discount';
                      }
                      final n = num.tryParse(v.trim());
                      if (n == null || n < 0) return 'Invalid value';
                      if (_discountType == '%' && n > 100) return 'Max 100%';
                      return null;
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ── Target ──
            _sectionLabel('Target', tt),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.border),
              ),
              child: Row(
                children: ['Store-wide', 'Category', 'Item'].map((target) {
                  final active = _adTarget == target;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _adTarget = target),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: active
                              ? kPrimary.withOpacity(0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                          border: active
                              ? Border.all(color: kPrimary, width: 1)
                              : null,
                        ),
                        child: Text(
                          target,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: active ? kPrimary : t.textMuted,
                            fontWeight: active
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontFamily: 'Poppins',
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 16),

            // ── Schedule ──
            _sectionLabel('Schedule', tt),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _dateTile(
                    label: 'Start Date',
                    date: _startDate,
                    icon: Icons.calendar_today_outlined,
                    onTap: () => _pickDate(isStart: true),
                    cardColor: cardColor,
                    t: t,
                    tt: tt,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _dateTile(
                    label: 'End Date',
                    date: _endDate,
                    icon: Icons.event_outlined,
                    onTap: () => _pickDate(isStart: false),
                    cardColor: cardColor,
                    t: t,
                    tt: tt,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: kPrimary.withOpacity(0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _editingAdId != null ? 'Update Ad' : 'Post Ad',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Tab 2 — History
  // ─────────────────────────────────────────────
  Widget _buildHistoryTab(
    Tk t,
    TextTheme tt,
    bool isDark,
    Color cardColor,
    String ownerUid,
  ) {
    _initStream(ownerUid); // ← initialize once, reuse after

    return StreamBuilder<List<AdModel>>(
      stream: _adsStream, // ← use cached stream
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildShimmerList(t, isDark, cardColor);
        }

        final ads = snapshot.data ?? [];

        if (ads.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.campaign_outlined, size: 48, color: t.textMuted),
                const SizedBox(height: 12),
                Text(
                  'No ads posted yet',
                  style: tt.bodyMedium?.copyWith(
                    color: t.textMuted,
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap "Create Ad" to post your first ad',
                  style: tt.labelSmall?.copyWith(
                    color: t.textMuted,
                    fontFamily: 'Poppins',
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: ads.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            return _adHistoryCard(
              ad: ads[index],
              t: t,
              tt: tt,
              isDark: isDark,
              cardColor: cardColor,
              ownerUid: ownerUid,
            );
          },
        );
      },
    );
  }

  // ── Shimmer loading list ──
  Widget _buildShimmerList(Tk t, bool isDark, Color cardColor) {
    final baseColor = isDark
        ? const Color(0xFF2A2A2A)
        : const Color(0xFFE0E0E0);
    final highlightColor = isDark
        ? const Color(0xFF3A3A3A)
        : const Color(0xFFF5F5F5);

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      period: const Duration(milliseconds: 1200),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 3,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => _shimmerCard(cardColor),
      ),
    );
  }

  Widget _shimmerCard(Color cardColor) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner placeholder
          Container(
            height: 130,
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title row
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      height: 22,
                      width: 56,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Description lines
                Container(
                  height: 11,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  height: 11,
                  width: 180,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),

                const SizedBox(height: 10),

                // Chips
                Row(
                  children: [
                    Container(
                      height: 22,
                      width: 70,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      height: 22,
                      width: 80,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // Date row
                Container(
                  height: 11,
                  width: 160,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),

                const SizedBox(height: 12),

                // Edit / Delete buttons
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _adHistoryCard({
    required AdModel ad,
    required Tk t,
    required TextTheme tt,
    required bool isDark,
    required Color cardColor,
    required String ownerUid,
  }) {
    final start = DateTime.tryParse(ad.startDate);
    final end = DateTime.tryParse(ad.endDate);
    final fmt = DateFormat('dd MMM yyyy');

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Banner ──
          if (ad.bannerBase64.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14),
              ),
              child: Image.memory(
                base64Decode(ad.bannerBase64),
                height: 130,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Title + active badge ──
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ad.title,
                        style: tt.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Poppins',
                          fontSize: 14,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => AdvService.toggleActive(
                        ownerUid,
                        ad.id,
                        !ad.isActive,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: ad.isActive
                              ? const Color(0xFF25D366).withOpacity(0.15)
                              : t.redBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          ad.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            color: ad.isActive ? const Color(0xFF25D366) : kRed,
                            fontFamily: 'Poppins',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 4),

                Text(
                  ad.description,
                  style: tt.bodySmall?.copyWith(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),

                const SizedBox(height: 8),

                // ── Discount + Target ──
                Row(
                  children: [
                    _chip(
                      '${ad.discountValue}${ad.discountType} off',
                      kPrimary,
                      t,
                    ),
                    const SizedBox(width: 6),
                    _chip(ad.target, t.textMuted, t),
                  ],
                ),

                const SizedBox(height: 8),

                // ── Schedule ──
                Row(
                  children: [
                    Icon(
                      Icons.date_range_outlined,
                      size: 13,
                      color: t.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${start != null ? fmt.format(start) : '-'}  →  ${end != null ? fmt.format(end) : '-'}',
                      style: tt.labelSmall?.copyWith(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: t.textMuted,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // ── Edit / Delete buttons ──
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _startEdit(ad),
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 14,
                          color: kPrimary,
                        ),
                        label: Text(
                          'Edit',
                          style: TextStyle(
                            color: kPrimary,
                            fontFamily: 'Poppins',
                            fontSize: 12,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: kPrimary),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _deleteAd(ad, ownerUid),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 14,
                          color: Colors.redAccent,
                        ),
                        label: const Text(
                          'Delete',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontFamily: 'Poppins',
                            fontSize: 12,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.redAccent),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color, Tk t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withOpacity(0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: color,
        fontFamily: 'Poppins',
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _buildBannerPreview(Tk t, TextTheme tt) {
    if (_pickedImage != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.file(_pickedImage!, fit: BoxFit.cover),
          Positioned(
            top: 8,
            right: 8,
            child: GestureDetector(
              onTap: () => setState(() => _pickedImage = null),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      );
    }

    if (_existingBase64 != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(base64Decode(_existingBase64!), fit: BoxFit.cover),
          Positioned(
            top: 8,
            right: 8,
            child: GestureDetector(
              onTap: _pickImage,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Change',
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'Poppins',
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.add_photo_alternate_outlined,
          size: 36,
          color: kPrimary.withOpacity(0.7),
        ),
        const SizedBox(height: 8),
        Text(
          'Tap to upload banner',
          style: tt.bodySmall?.copyWith(
            color: t.textMuted,
            fontFamily: 'Poppins',
          ),
        ),
        Text(
          'Recommended: 1200 × 400 px',
          style: tt.labelSmall?.copyWith(
            color: t.textMuted,
            fontSize: 10,
            fontFamily: 'Poppins',
          ),
        ),
      ],
    );
  }

  // ── Helpers ──
  Widget _sectionLabel(String text, TextTheme tt) => Text(
    text,
    style: tt.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontFamily: 'Poppins',
      fontSize: 12,
    ),
  );

  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    required bool isDark,
    required Color cardColor,
    required Tk t,
    required TextTheme tt,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    maxLines: maxLines,
    keyboardType: keyboardType,
    validator: validator,
    style: tt.bodyMedium?.copyWith(fontFamily: 'Poppins', fontSize: 13),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: t.textMuted,
        fontFamily: 'Poppins',
        fontSize: 12,
      ),
      filled: true,
      fillColor: cardColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: t.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: t.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: kPrimary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    ),
  );

  Widget _dateTile({
    required String label,
    required DateTime? date,
    required IconData icon,
    required VoidCallback onTap,
    required Color cardColor,
    required Tk t,
    required TextTheme tt,
  }) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: date != null ? kPrimary : t.border,
          width: date != null ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: date != null ? kPrimary : t.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              date != null ? DateFormat('dd MMM yyyy').format(date) : label,
              style: tt.bodySmall?.copyWith(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: date != null ? kPrimary : t.textMuted,
                fontWeight: date != null ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// Add this at the BOTTOM of adv_page.dart, outside _advpageState

class _AdHistoryTab extends StatefulWidget {
  final String ownerUid;
  final Tk t;
  final TextTheme tt;
  final bool isDark;
  final Color cardColor;
  final Function(AdModel) onEdit;
  final Function(AdModel, String) onDelete;

  const _AdHistoryTab({
    required this.ownerUid,
    required this.t,
    required this.tt,
    required this.isDark,
    required this.cardColor,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_AdHistoryTab> createState() => _AdHistoryTabState();
}

class _AdHistoryTabState extends State<_AdHistoryTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true; // ← keeps tab alive on switch

  late final Stream<List<AdModel>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = AdvService.ownerAdsStream(widget.ownerUid); // ← created once
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // required for AutomaticKeepAliveClientMixin
    final t = widget.t;
    final tt = widget.tt;
    final isDark = widget.isDark;
    final cardColor = widget.cardColor;

    return StreamBuilder<List<AdModel>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildShimmerList(t, isDark, cardColor);
        }

        final ads = snapshot.data ?? [];

        if (ads.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.campaign_outlined, size: 48, color: t.textMuted),
                const SizedBox(height: 12),
                Text(
                  'No ads posted yet',
                  style: tt.bodyMedium?.copyWith(
                    color: t.textMuted,
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap "Create Ad" to post your first ad',
                  style: tt.labelSmall?.copyWith(
                    color: t.textMuted,
                    fontFamily: 'Poppins',
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: ads.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final ad = ads[index];
            final fmt = DateFormat('dd MMM yyyy');
            final start = DateTime.tryParse(ad.startDate);
            final end = DateTime.tryParse(ad.endDate);

            return Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ad.bannerBase64.isNotEmpty)
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(14),
                      ),
                      child: Image.memory(
                        base64Decode(ad.bannerBase64),
                        height: 130,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                ad.title,
                                style: tt.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Poppins',
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => AdvService.toggleActive(
                                widget.ownerUid,
                                ad.id,
                                !ad.isActive,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: ad.isActive
                                      ? const Color(
                                          0xFF25D366,
                                        ).withOpacity(0.15)
                                      : t.redBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  ad.isActive ? 'Active' : 'Inactive',
                                  style: TextStyle(
                                    color: ad.isActive
                                        ? const Color(0xFF25D366)
                                        : kRed,
                                    fontFamily: 'Poppins',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ad.description,
                          style: tt.bodySmall?.copyWith(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _chip(
                              '${ad.discountValue}${ad.discountType} off',
                              kPrimary,
                            ),
                            const SizedBox(width: 6),
                            _chip(ad.target, t.textMuted),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.date_range_outlined,
                              size: 13,
                              color: t.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${start != null ? fmt.format(start) : '-'}  →  ${end != null ? fmt.format(end) : '-'}',
                              style: tt.labelSmall?.copyWith(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                color: t.textMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => widget.onEdit(ad),
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 14,
                                  color: kPrimary,
                                ),
                                label: Text(
                                  'Edit',
                                  style: TextStyle(
                                    color: kPrimary,
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: kPrimary),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    widget.onDelete(ad, widget.ownerUid),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 14,
                                  color: Colors.redAccent,
                                ),
                                label: const Text(
                                  'Delete',
                                  style: TextStyle(
                                    color: Colors.redAccent,
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: Colors.redAccent,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _chip(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withOpacity(0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: color,
        fontFamily: 'Poppins',
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _buildShimmerList(Tk t, bool isDark, Color cardColor) {
    final baseColor = isDark
        ? const Color(0xFF2A2A2A)
        : const Color(0xFFE0E0E0);
    final highlightColor = isDark
        ? const Color(0xFF3A3A3A)
        : const Color(0xFFF5F5F5);

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      period: const Duration(milliseconds: 1200),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 3,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => _shimmerCard(cardColor),
      ),
    );
  }

  Widget _shimmerCard(Color cardColor) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 130,
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      height: 22,
                      width: 56,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  height: 11,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  height: 11,
                  width: 180,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      height: 22,
                      width: 70,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      height: 22,
                      width: 80,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  height: 11,
                  width: 160,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
