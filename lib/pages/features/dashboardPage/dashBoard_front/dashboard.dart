import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:ownerside/pages/features/dashboardPage/dashBoard_front/suggestions_page.dart';
import 'package:ownerside/pages/features/dashboardPage/dashboard_back/suggestions_backend.dart';
import 'package:ownerside/pages/sessions/user_session_provider.dart';
import 'package:ownerside/pages/themes/design_tokens.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:ownerside/pages/features/dashboardPage/dashboard_back/dashBoardbackend.dart';
import 'package:ownerside/pages/navigation/bottom_navigation.dart';

class DashBoard_page extends StatefulWidget {
  const DashBoard_page({super.key});

  @override
  State<DashBoard_page> createState() => _DashBoard();
}

class _DashBoard extends State<DashBoard_page> {
  RevenueChartFilter _chartFilter = RevenueChartFilter.week;
  int _selectedYear = DateTime.now().year;

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  // ── WhatsApp launcher ───────────────────────────────────────────────────
  Future<void> _openWhatsApp(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final withCode = cleaned.startsWith('+') ? cleaned : '+91$cleaned';
    final uri = Uri.parse('https://wa.me/$withCode');

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      debugPrint('Could not open WhatsApp for $withCode');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tt = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
    final ownerUid = context.watch<UserSession>().ownerUid;

    final primary = cs.primary;
    final bgColor = theme.scaffoldBackgroundColor;
    final cardColor = theme.cardColor;
    final textColor = tt.bodyLarge!.color!;
    final subtleColor = tt.bodySmall!.color!;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor,
        foregroundColor: theme.appBarTheme.foregroundColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: theme.dividerColor, height: 1),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              margin: const EdgeInsets.symmetric(vertical: 40),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: primary,
              ),
              child: const Icon(
                Icons.storefront,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'VMART',
              style: tt.titleMedium?.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            CircleAvatar(
              radius: 14,
              backgroundColor: primary,
              child: Text(
                "SV",
                style: tt.labelSmall?.copyWith(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 24, left: 16, right: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Greeting + date ────────────────────────────────────────────
            Row(
              children: [
                Text(
                  "${_getGreeting()}, SV 👋",
                  style: tt.titleLarge?.copyWith(fontSize: 18),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: cardColor,
                    border: Border.all(width: 0.4, color: theme.dividerColor),
                  ),
                  child: Text(
                    DateFormat('dd MMM').format(DateTime.now()),
                    style: tt.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text("Here's what's happening today", style: tt.bodySmall),
            const SizedBox(height: 16),

            // ── Stat cards + Weekly Revenue chart ──────────────────────────
            StreamBuilder<DashboardMetrics>(
              stream: DashboardService.metricsStream(),
              builder: (context, snapshot) {
                final metrics = snapshot.data;
                final revVal = metrics != null
                    ? NumberFormat.currency(
                        symbol: '₹',
                        decimalDigits: 0,
                        locale: 'en_IN',
                      ).format(metrics.revenueToday)
                    : '₹0';
                final ordVal = metrics != null ? '${metrics.ordersToday}' : '0';
                final stockVal = metrics != null ? '${metrics.itemsInStock}' : '0';
                final custVal = metrics != null ? '${metrics.totalCustomers}' : '0';

                final revPct = metrics?.revenuePercent ?? '0%';
                final revUp = metrics?.isRevenueUp ?? true;

                final ordPct = metrics?.ordersPercent ?? '0%';
                final ordUp = metrics?.isOrdersUp ?? true;

                final stockPct = metrics?.stockPercent ?? '0%';
                final stockUp = metrics?.isStockUp ?? true;

                final custPct = metrics?.customersPercent ?? '0%';
                final custUp = metrics?.isCustomersUp ?? true;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: statCard(
                            color: primary,
                            value: revVal,
                            label: "Revenue today",
                            percent: revPct,
                            isUp: revUp,
                            isDarkMode: isDark,
                          ),
                        ),
                        Expanded(
                          child: statCard(
                            color: primary,
                            value: ordVal,
                            label: "Orders today",
                            percent: ordPct,
                            isUp: ordUp,
                            isDarkMode: isDark,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: statCard(
                            color: primary.withOpacity(0.75),
                            value: stockVal,
                            label: "Items in stock",
                            percent: stockPct,
                            isUp: stockUp,
                            isDarkMode: isDark,
                          ),
                        ),
                        Expanded(
                          child: statCard(
                            color: primary.withOpacity(0.75),
                            value: custVal,
                            label: "Customers",
                            percent: custPct,
                            isUp: custUp,
                            isDarkMode: isDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ── Revenue Analytics Chart ─────────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Revenue Analytics",
                          style: tt.titleMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        // Filter Selector (Day, Week, Month, Year)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white10
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: RevenueChartFilter.values.map((f) {
                              final isSelected = f == _chartFilter;
                              final label =
                                  f.name[0].toUpperCase() +
                                  f.name.substring(1);
                              return GestureDetector(
                                onTap: () => setState(() => _chartFilter = f),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? primary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: isSelected
                                          ? Colors.white
                                          : subtleColor,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),

                    if (_chartFilter == RevenueChartFilter.year) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text("Select Year: ", style: tt.bodySmall),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                width: 0.5,
                                color: theme.dividerColor,
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: (metrics?.availableYears.contains(_selectedYear) == true)
                                    ? _selectedYear
                                    : (metrics?.availableYears.isNotEmpty == true
                                        ? metrics!.availableYears.first
                                        : DateTime.now().year),
                                isDense: true,
                                icon: Icon(
                                  Icons.arrow_drop_down,
                                  color: primary,
                                  size: 18,
                                ),
                                items: (metrics?.availableYears.isNotEmpty == true
                                        ? metrics!.availableYears
                                        : [DateTime.now().year])
                                    .map(
                                      (y) => DropdownMenuItem<int>(
                                        value: y,
                                        child: Text(
                                          '$y',
                                          style: tt.bodySmall?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedYear = val);
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 8),

                    // Calculate dynamic chart data based on filter & year selection
                    Builder(
                      builder: (context) {
                        final chartData = DashboardService.calculateChartData(
                          rawOrdersMap: metrics?.rawOrdersMap,
                          filter: _chartFilter,
                          selectedYear: _selectedYear,
                        );

                        return Container(
                          height: 180,
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(
                                  isDark ? 0.3 : 0.05,
                                ),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                          child: BarChart(
                            BarChartData(
                              maxY: chartData.maxValue > 0
                                  ? chartData.maxValue * 1.2
                                  : 1000,
                              borderData: FlBorderData(show: false),
                              gridData: const FlGridData(show: false),
                              titlesData: FlTitlesData(
                                leftTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (value, meta) {
                                      final idx = value.toInt();
                                      if (idx < 0 ||
                                          idx >= chartData.labels.length) {
                                        return const SizedBox.shrink();
                                      }
                                      final isHigh =
                                          idx == chartData.highlightedIndex;
                                      return Text(
                                        chartData.labels[idx],
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: isHigh ? primary : subtleColor,
                                          fontWeight: isHigh
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              barGroups: List.generate(
                                chartData.values.length,
                                (i) {
                                  return barData(
                                    i,
                                    chartData.values[i],
                                    i == chartData.highlightedIndex,
                                    isDark,
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            // ── New Users ──────────────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "New Users",
                  style: tt.titleMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Registered',
                    style: tt.labelSmall?.copyWith(
                      color: primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            StreamBuilder<List<NewUserModel>>(
              stream: DashboardService.allUsersStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: CircularProgressIndicator(color: primary),
                    ),
                  );
                }

                final users = snapshot.data ?? [];

                if (users.isEmpty) {
                  return Container(
                    height: 100,
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'No users registered yet',
                        style: tt.bodySmall?.copyWith(fontSize: 13),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    return _userCard(
                      user: users[index],
                      primary: primary,
                      cardColor: cardColor,
                      isDark: isDark,
                      tt: tt,
                    );
                  },
                );
              },
            ),

            const SizedBox(height: 20),
            SuggestionsWidget(ownerUid: ownerUid),

            const SizedBox(height: 20),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentTab: NavTab.dashboard),
    );
  }

  // ── User card ────────────────────────────────────────────────────────────
  Widget _userCard({
    required NewUserModel user,
    required Color primary,
    required Color cardColor,
    required bool isDark,
    required TextTheme tt,
  }) {
    final joinedDate = DateFormat(
      'dd MMM yyyy, hh:mm a',
    ).format(user.createdAt);
    final initials = user.name.isNotEmpty
        ? user.name
              .trim()
              .split(' ')
              .map((e) => e[0])
              .take(2)
              .join()
              .toUpperCase()
        : '?';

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
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Row 1: Avatar + name + joined date ──
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: primary.withOpacity(0.15),
                child: Text(
                  initials,
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    fontFamily: 'Poppins',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: tt.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Joined $joinedDate',
                      style: tt.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          Divider(height: 1, color: isDark ? Colors.white10 : Colors.black),
          const SizedBox(height: 10),

          // ── Row 2: Email ──
          _infoRow(
            icon: Icons.email_outlined,
            text: user.email,
            primary: primary,
            tt: tt,
          ),
          const SizedBox(height: 6),

          // ── Row 3: Phone (tappable → WhatsApp) ──
          GestureDetector(
            onTap: () => _openWhatsApp(user.phoneNumber),
            child: Row(
              children: [
                Icon(Icons.phone_outlined, size: 15, color: primary),
                const SizedBox(width: 6),
                Text(
                  user.phoneNumber,
                  style: tt.bodyMedium?.copyWith(
                    fontSize: 12,
                    color: primary,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                    decorationColor: primary,
                  ),
                ),
                const SizedBox(width: 6),
                // WhatsApp badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF25D366).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.chat,
                        size: 10,
                        color: Color(0xFF25D366),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'WhatsApp',
                        style: tt.labelSmall?.copyWith(
                          color: const Color(0xFF25D366),
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Location block (if available) ──
          if (user.location != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: isDark ? Colors.white10 : Colors.black),
            const SizedBox(height: 10),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_outlined, size: 15, color: primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (user.location!.buildingName.isNotEmpty)
                        _locationLine(
                          '${user.location!.buildingName}, Floor ${user.location!.floorNo}',
                          tt,
                          bold: true,
                        ),
                      if (user.location!.address.isNotEmpty)
                        _locationLine(user.location!.address, tt),
                      if (user.location!.landmark.isNotEmpty)
                        _locationLine('Near: ${user.location!.landmark}', tt),
                      _locationLine(
                        '${user.location!.city} – ${user.location!.pincode}',
                        tt,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String text,
    required Color primary,
    required TextTheme tt,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15, color: primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: tt.bodyMedium?.copyWith(fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _locationLine(String text, TextTheme tt, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(
        text,
        style: tt.bodySmall?.copyWith(
          fontSize: 11,
          fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
    );
  }
}

class SuggestionsWidget extends StatefulWidget {
  final String ownerUid;

  const SuggestionsWidget({super.key, required this.ownerUid});

  @override
  State<SuggestionsWidget> createState() => _SuggestionsWidgetState();
}

class _SuggestionsWidgetState extends State<SuggestionsWidget> {
  late Stream<List<SuggestionModel>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = SuggestionsService.pendingStream(widget.ownerUid);
  }

  @override
  void didUpdateWidget(covariant SuggestionsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerUid != widget.ownerUid) {
      setState(() {
        _stream = SuggestionsService.pendingStream(widget.ownerUid);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tk.of(context);
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return StreamBuilder<List<SuggestionModel>>(
      stream: _stream,
      builder: (context, snapshot) {
        final suggestions = snapshot.data ?? [];
        final pendingCount = suggestions.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      'Customer Suggestions',
                      style: tt.titleMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    if (pendingCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: kAmber.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$pendingCount',
                          style: TextStyle(
                            color: kAmber,
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          SuggestionsPage(ownerUid: widget.ownerUid),
                    ),
                  ),
                  child: Text(
                    'View All',
                    style: TextStyle(
                      color: kPrimary,
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // ── Content ──
            if (snapshot.connectionState == ConnectionState.waiting)
              Container(
                height: 80,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: CircularProgressIndicator(
                    color: kPrimary,
                    strokeWidth: 2,
                  ),
                ),
              )
            else if (suggestions.isEmpty)
              Container(
                height: 80,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    'No pending suggestions',
                    style: tt.bodySmall?.copyWith(
                      color: t.textMuted,
                      fontFamily: 'Poppins',
                      fontSize: 13,
                    ),
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: suggestions.take(3).length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final s = suggestions[i];
                  return Container(
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: kAmber.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: kPrimary.withOpacity(0.15),
                          child: Text(
                            s.customerName.isNotEmpty
                                ? s.customerName[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: kPrimary,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Poppins',
                              fontSize: 12,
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
                                style: tt.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.message,
                                style: tt.bodySmall?.copyWith(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Quick approve/reject
                        Column(
                          children: [
                            GestureDetector(
                              onTap: () => SuggestionsService.approve(
                                widget.ownerUid,
                                s.id,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF25D366,
                                  ).withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Color(0xFF25D366),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            GestureDetector(
                              onTap: () => SuggestionsService.reject(
                                widget.ownerUid,
                                s.id,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: kRed.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(Icons.close, size: 14, color: kRed),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
