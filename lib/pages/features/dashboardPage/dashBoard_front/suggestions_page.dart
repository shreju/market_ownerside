import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ownerside/pages/features/dashboardPage/dashboard_back/suggestions_backend.dart';

import 'package:ownerside/pages/themes/design_tokens.dart';
import 'package:shimmer/shimmer.dart';

class SuggestionsPage extends StatefulWidget {
  final String ownerUid;

  const SuggestionsPage({super.key, required this.ownerUid});

  @override
  State<SuggestionsPage> createState() => _SuggestionsPageState();
}

class _SuggestionsPageState extends State<SuggestionsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late final Stream<List<SuggestionModel>> _stream;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _stream = SuggestionsService.suggestionsStream(widget.ownerUid);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.surface,
        elevation: 0,
        title: Text(
          'Customer Suggestions',
          style: tt.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(46),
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
                  fontSize: 12,
                ),
                tabs: const [
                  Tab(text: 'Pending'),
                  Tab(text: 'Approved'),
                  Tab(text: 'Rejected'),
                ],
              ),
            ],
          ),
        ),
      ),
      body: StreamBuilder<List<SuggestionModel>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildShimmer(isDark, cardColor);
          }

          final all = snapshot.data ?? [];
          final pending = all
              .where((s) => s.status == SuggestionStatus.pending)
              .toList();
          final approved = all
              .where((s) => s.status == SuggestionStatus.approved)
              .toList();
          final rejected = all
              .where((s) => s.status == SuggestionStatus.rejected)
              .toList();

          return TabBarView(
            controller: _tabController,
            children: [
              _buildList(pending, t, tt, isDark, cardColor),
              _buildList(approved, t, tt, isDark, cardColor),
              _buildList(rejected, t, tt, isDark, cardColor),
            ],
          );
        },
      ),
    );
  }

  Widget _buildList(
    List<SuggestionModel> items,
    Tk t,
    TextTheme tt,
    bool isDark,
    Color cardColor,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lightbulb_outline, size: 48, color: t.textMuted),
            const SizedBox(height: 12),
            Text(
              'No suggestions here',
              style: tt.bodyMedium?.copyWith(
                color: t.textMuted,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) =>
          _suggestionCard(items[i], t, tt, isDark, cardColor),
    );
  }

  Widget _suggestionCard(
    SuggestionModel s,
    Tk t,
    TextTheme tt,
    bool isDark,
    Color cardColor,
  ) {
    final fmt = DateFormat('dd MMM yyyy, hh:mm a');

    Color statusColor;
    Color statusBg;
    String statusLabel;
    IconData statusIcon;

    switch (s.status) {
      case SuggestionStatus.approved:
        statusColor = const Color(0xFF25D366);
        statusBg = const Color(0xFF25D366);
        statusLabel = 'Approved';
        statusIcon = Icons.check_circle_outline;
        break;
      case SuggestionStatus.rejected:
        statusColor = kRed;
        statusBg = kRed;
        statusLabel = 'Rejected';
        statusIcon = Icons.cancel_outlined;
        break;
      default:
        statusColor = kAmber;
        statusBg = kAmber;
        statusLabel = 'Pending';
        statusIcon = Icons.hourglass_empty_outlined;
    }

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header: name + status ──
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: kPrimary.withOpacity(0.15),
                child: Text(
                  s.customerName.isNotEmpty
                      ? s.customerName[0].toUpperCase()
                      : '?',
                  style: TextStyle(
                    color: kPrimary,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins',
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.customerName,
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      fmt.format(s.createdAt),
                      style: tt.labelSmall?.copyWith(
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        color: t.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 11, color: statusColor),
                    const SizedBox(width: 3),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          Divider(height: 1, color: isDark ? Colors.white10 : Colors.black12),
          const SizedBox(height: 10),

          // ── Message ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lightbulb_outline, size: 15, color: kPrimary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.message,
                  style: tt.bodySmall?.copyWith(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),

          // ── Actions (only for pending) ──
          if (s.status == SuggestionStatus.pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        SuggestionsService.approve(widget.ownerUid, s.id),
                    icon: const Icon(
                      Icons.check,
                      size: 14,
                      color: Color(0xFF25D366),
                    ),
                    label: const Text(
                      'Approve',
                      style: TextStyle(
                        color: Color(0xFF25D366),
                        fontFamily: 'Poppins',
                        fontSize: 12,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF25D366)),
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
                    onPressed: () =>
                        SuggestionsService.reject(widget.ownerUid, s.id),
                    icon: const Icon(
                      Icons.close,
                      size: 14,
                      color: Colors.redAccent,
                    ),
                    label: const Text(
                      'Reject',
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
                const SizedBox(width: 8),
                // Delete button
                OutlinedButton(
                  onPressed: () =>
                      SuggestionsService.delete(widget.ownerUid, s.id),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: t.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                  ),
                  child: Icon(
                    Icons.delete_outline,
                    size: 16,
                    color: t.textMuted,
                  ),
                ),
              ],
            ),
          ],

          // ── Delete only for approved/rejected ──
          if (s.status != SuggestionStatus.pending) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () => SuggestionsService.delete(widget.ownerUid, s.id),
                child: Text(
                  'Delete',
                  style: TextStyle(
                    color: t.textMuted,
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    decoration: TextDecoration.underline,
                    decorationColor: t.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildShimmer(bool isDark, Color cardColor) {
    final baseColor = isDark
        ? const Color(0xFF2A2A2A)
        : const Color(0xFFE0E0E0);
    final highlightColor = isDark
        ? const Color(0xFF3A3A3A)
        : const Color(0xFFF5F5F5);

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => Container(
          height: 120,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}
