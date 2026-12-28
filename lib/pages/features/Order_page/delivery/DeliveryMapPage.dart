import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ownerside/pages/features/Order_page/order_backend/orders_backend.dart';

// ─────────────────────────────────────────────────────────────
// DeliveryMapPage — Blinkit-style delivery agent navigation
// Designed for the owner/employee app (delivery agent's view)
//
// Reads from Firebase Realtime DB `/orders/{orderId}`:
//   username, phone, location, latitude, longitude,
//   grand_total, subtotal, items, status, outfordelivery,
//   delivered, timestamp
//
// Usage (minimal — fetches everything from Firebase):
//   DeliveryMapPage(orderId: '-OtEriw42XkANN8E0vzU')
// ─────────────────────────────────────────────────────────────

// Blinkit-style brand palette (orange variant)
class _Brand {
  static const Color orange = Color(0xFFFC8019);
  static const Color orangeDark = Color(0xFFE56F0F);
  static const Color orangeSoft = Color(0xFFFFF1E5);
  static const Color ink = Color(0xFF1C1C1C);
  static const Color inkSoft = Color(0xFF3D3D3D);
  static const Color muted = Color(0xFF7A7A7A);
  static const Color line = Color(0xFFEDEDED);
  static const Color bg = Color(0xFFF5F5F5);
  static const Color card = Colors.white;
  static const Color success = Color(0xFF1BA672);
  static const Color danger = Color(0xFFE53935);
  static const Color routeBlue = Color(0xFF3D7AF5);
}

class DeliveryMapPage extends StatefulWidget {
  final String orderId;

  // All optional — if null, fetched from Firebase /orders/{orderId}
  final String? deliveryAddress;
  final String? customerName;
  final String? customerPhone;
  final int? itemCount;
  final double? orderTotal;
  final String? paymentMode;
  final String? addressLabel;
  final String? addressLandmark;

  const DeliveryMapPage({
    super.key,
    required this.orderId,
    this.deliveryAddress,
    this.customerName,
    this.customerPhone,
    this.itemCount,
    this.orderTotal,
    this.paymentMode,
    this.addressLabel,
    this.addressLandmark,
  });

  @override
  State<DeliveryMapPage> createState() => _DeliveryMapPageState();
}

class _DeliveryMapPageState extends State<DeliveryMapPage>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final DraggableScrollableController _sheetCtrl =
      DraggableScrollableController();

  // Order data (loaded from Firebase, or props override)
  String? _customerName;
  String? _customerPhone;
  String? _deliveryAddress;
  int? _itemCount;
  double? _orderTotal;
  String? _paymentMode;
  String? _orderStatus;
  String? _assignedTo; // employee UID who is delivering this order

  LatLng? _customerLocation;
  LatLng? _agentLocation;
  List<LatLng> _routePoints = [];

  bool _loading = true;
  String? _error;
  String _coordsSource = '';

  bool _navigationStarted = false;
  bool _arrived = false;

  double _distanceMeters = 0;
  int _durationSeconds = 0;

  double _bearing = 0;
  LatLng? _prevAgentLocation;

  StreamSubscription<Position>? _positionSub;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _sheetCtrl.dispose();
    super.dispose();
  }

  // ── Init ──────────────────────────────────────────────────────

  Future<void> _init() async {
    try {
      await _loadOrderFromFirebase();

      if (_customerLocation == null) {
        throw 'Could not find customer location for this order.';
      }

      final ok = await _ensureLocationPermission();
      if (!ok) throw 'Location permission denied';

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _agentLocation = LatLng(pos.latitude, pos.longitude);

      await _fetchRoute();

      if (!mounted) return;
      setState(() => _loading = false);

      WidgetsBinding.instance.addPostFrameCallback((_) => _fitBounds());

      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen(_onPositionUpdate);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  // Read the order node directly from Realtime DB and populate fields.
  Future<void> _loadOrderFromFirebase() async {
    try {
      final snap = await FirebaseDatabase.instance
          .ref('orders/${widget.orderId}')
          .get();

      Map<String, dynamic>? data;
      if (snap.exists && snap.value is Map) {
        data = Map<String, dynamic>.from(snap.value as Map);
      }

      _customerName =
          widget.customerName ?? (data?['username'] as String?) ?? 'Customer';

      _customerPhone = widget.customerPhone ?? (data?['phone']?.toString());

      _deliveryAddress =
          widget.deliveryAddress ?? (data?['location'] as String?) ?? '';

      _orderTotal =
          widget.orderTotal ??
          (data?['grand_total'] != null
              ? (data!['grand_total'] as num).toDouble()
              : null);

      if (widget.itemCount != null) {
        _itemCount = widget.itemCount;
      } else if (data?['items'] != null) {
        final items = data!['items'];
        if (items is Map) {
          _itemCount = items.length;
        } else if (items is List) {
          _itemCount = items.length;
        }
      }

      _paymentMode =
          widget.paymentMode ?? (data?['payment_mode'] as String?) ?? 'COD';

      _orderStatus = data?['status'] as String?;
      _assignedTo = data?['assignedTo'] as String?;

      // Coords: prefer DB lat/lng → OrderService → geocode
      final dbLat = (data?['latitude'] as num?)?.toDouble();
      final dbLng = (data?['longitude'] as num?)?.toDouble();
      if (dbLat != null && dbLng != null) {
        _customerLocation = LatLng(dbLat, dbLng);
        _coordsSource = 'exact';
        return;
      }

      try {
        final fromSvc = await OrderService.resolveCustomerCoords(
          widget.orderId,
        );
        if (fromSvc != null) {
          _customerLocation = LatLng(fromSvc.latitude, fromSvc.longitude);
          _coordsSource = 'exact';
          return;
        }
      } catch (_) {}

      if (_deliveryAddress != null && _deliveryAddress!.isNotEmpty) {
        try {
          final locations = await locationFromAddress(_deliveryAddress!);
          if (locations.isNotEmpty) {
            _customerLocation = LatLng(
              locations.first.latitude,
              locations.first.longitude,
            );
            _coordsSource = 'approx';
          }
        } catch (e) {
          debugPrint('geocoding error: $e');
        }
      }
    } catch (e) {
      debugPrint('Firebase order load error: $e');
      _customerName = widget.customerName ?? 'Customer';
      _customerPhone = widget.customerPhone;
      _deliveryAddress = widget.deliveryAddress ?? '';
      _orderTotal = widget.orderTotal;
      _itemCount = widget.itemCount;
      _paymentMode = widget.paymentMode ?? 'COD';
    }
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) throw 'Please enable Location services and try again.';
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) {
      throw 'Location permission permanently denied. Enable it in app settings.';
    }
    return perm == LocationPermission.always ||
        perm == LocationPermission.whileInUse;
  }

  // ── Position updates ──────────────────────────────────────────

  Future<void> _onPositionUpdate(Position pos) async {
    if (!mounted) return;
    final newLoc = LatLng(pos.latitude, pos.longitude);

    if (_agentLocation != null) {
      _bearing = _calcBearing(_agentLocation!, newLoc);
    }
    _prevAgentLocation = _agentLocation;
    _agentLocation = newLoc;

    await _fetchRoute();
    if (!mounted) return;
    setState(() {});

    if (_navigationStarted && !_arrived) {
      _mapController.move(newLoc, 18);
      _mapController.rotate(-_bearing);
    }

    if (_customerLocation != null) {
      final dist = const Distance().as(
        LengthUnit.Meter,
        newLoc,
        _customerLocation!,
      );
      if (dist < 30 && !_arrived) {
        setState(() => _arrived = true);
        _showArrivedSheet();
      }
    }
  }

  // ── Route fetching ────────────────────────────────────────────

  Future<void> _fetchRoute() async {
    if (_agentLocation == null || _customerLocation == null) return;

    final from = '${_agentLocation!.longitude},${_agentLocation!.latitude}';
    final to = '${_customerLocation!.longitude},${_customerLocation!.latitude}';
    final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/'
      '$from;$to?overview=full&geometries=geojson&annotations=false',
    );

    try {
      final res = await http.get(url).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final routes = data['routes'] as List?;
      if (routes == null || routes.isEmpty) return;

      final route = routes.first as Map<String, dynamic>;
      final coords = (route['geometry']['coordinates'] as List)
          .map(
            (c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
          )
          .toList();

      _routePoints = coords;
      _distanceMeters = (route['distance'] as num).toDouble();
      _durationSeconds = (route['duration'] as num).toInt();

      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('OSRM error: $e');
    }
  }

  // ── Camera helpers ────────────────────────────────────────────

  void _fitBounds() {
    if (_agentLocation == null || _customerLocation == null) return;
    final bounds = LatLngBounds.fromPoints([
      _agentLocation!,
      _customerLocation!,
      ..._routePoints,
    ]);
    _mapController.rotate(0);
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.fromLTRB(60, 160, 60, 320),
      ),
    );
  }

  void _startNavigation() {
    setState(() => _navigationStarted = true);
    _sheetCtrl.animateTo(
      0.18,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
    if (_agentLocation != null) {
      _mapController.move(_agentLocation!, 18);
      _mapController.rotate(-_bearing);
    }
  }

  void _stopNavigation() {
    setState(() => _navigationStarted = false);
    _sheetCtrl.animateTo(
      0.42,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
    _fitBounds();
  }

  // ── Quick actions ─────────────────────────────────────────────

  Future<void> _callCustomer() async {
    final phone = _customerPhone;
    if (phone == null || phone.isEmpty) {
      _toast('No phone number on file');
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _toast('Unable to open dialer');
    }
  }

  Future<void> _openExternalNav() async {
    if (_customerLocation == null) return;
    final lat = _customerLocation!.latitude;
    final lng = _customerLocation!.longitude;
    final uri = Uri.parse('google.navigation:q=$lat,$lng&mode=d');
    final fallback = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      await launchUrl(fallback, mode: LaunchMode.externalApplication);
    }
  }

  void _copyOrderId() {
    Clipboard.setData(ClipboardData(text: widget.orderId));
    _toast('Order ID copied');
  }

  Future<void> _markDelivered() async {
    try {
      final db = FirebaseDatabase.instance;
      final nowMs = DateTime.now().millisecondsSinceEpoch;

      // 1) Mark the order as delivered
      await db.ref('orders/${widget.orderId}').update({
        'delivered': true,
        'outfordelivery': false,
        'status': 'delivered',
        'deliveredAt': nowMs,
      });

      // 2) Free up the delivery employee so they can take new orders
      //    `assignedTo` on the order holds the employee's UID.
      //    ⚠️ If your employee path is different (e.g. /users or
      //    /delivery_agents), change the path string below.
      if (_assignedTo != null && _assignedTo!.isNotEmpty) {
        await db.ref('employees/$_assignedTo').update({
          'is_available': true,
          'lastDeliveredOrder': widget.orderId,
          'lastDeliveredAt': nowMs,
        });
      }

      if (!mounted) return;
      Navigator.pop(context); // close arrived sheet
      Navigator.pop(context); // close map page
      _toast('Order marked as delivered');
    } catch (e) {
      _toast('Failed to update: $e');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontFamily: 'Poppins')),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _Brand.ink,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ── Arrived bottom sheet ──────────────────────────────────────

  void _showArrivedSheet() {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: _Brand.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _Brand.success.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: _Brand.success,
                size: 44,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'You have arrived',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 22,
                color: _Brand.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Hand over the order to ${_customerName ?? 'the customer'}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                color: _Brand.muted,
                fontSize: 13,
              ),
            ),
            if (_isCod && _orderTotal != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _Brand.orangeSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _Brand.orange.withOpacity(0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.payments_rounded,
                      color: _Brand.orange,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Collect ₹${_orderTotal!.toStringAsFixed(_orderTotal! % 1 == 0 ? 0 : 2)} cash',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: _Brand.orange,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _Brand.ink,
                      side: const BorderSide(color: _Brand.line, width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _callCustomer,
                    icon: const Icon(Icons.call_rounded, size: 18),
                    label: const Text(
                      'Call',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _Brand.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    onPressed: _markDelivered,
                    child: const Text(
                      'Mark as Delivered',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Computed values ───────────────────────────────────────────

  String get _distanceLabel {
    if (_distanceMeters == 0) return '--';
    if (_distanceMeters < 1000) {
      return '${_distanceMeters.toStringAsFixed(0)} m';
    }
    return '${(_distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  String get _etaLabel {
    if (_durationSeconds == 0) return '--';
    final mins = (_durationSeconds / 60).ceil();
    if (mins < 60) return '$mins min';
    final h = mins ~/ 60;
    final m = mins % 60;
    return '${h}h ${m}m';
  }

  String get _shortOrderId {
    final id = widget.orderId;
    if (id.length <= 8) return id.toUpperCase();
    return '#${id.substring(id.length - 6).toUpperCase()}';
  }

  bool get _isCod {
    final m = _paymentMode?.toLowerCase() ?? '';
    return m == 'cod' || m.contains('cash');
  }

  double _calcBearing(LatLng from, LatLng to) {
    final lat1 = from.latitudeInRad;
    final lat2 = to.latitudeInRad;
    final dLng = to.longitudeInRad - from.longitudeInRad;
    final y = math.sin(dLng) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_loading) return _buildLoading();
    if (_error != null) return _buildError();

    return Scaffold(
      backgroundColor: _Brand.bg,
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _customerLocation!,
              initialZoom: 14,
              minZoom: 4,
              maxZoom: 19,
              interactionOptions: InteractionOptions(
                flags: _navigationStarted
                    ? InteractiveFlag.none
                    : InteractiveFlag.all,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.ownerside.app',
              ),
              if (_routePoints.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 10,
                      color: Colors.black.withOpacity(0.15),
                    ),
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 6,
                      color: _Brand.orange,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  if (_customerLocation != null)
                    Marker(
                      point: _customerLocation!,
                      width: 150,
                      height: 80,
                      child: _CustomerPin(name: _customerName ?? 'Customer'),
                    ),
                  if (_agentLocation != null)
                    Marker(
                      point: _agentLocation!,
                      width: 60,
                      height: 60,
                      child: _navigationStarted
                          ? _NavigationPin(bearing: _bearing)
                          : const _AgentPin(),
                    ),
                ],
              ),
            ],
          ),

          SafeArea(child: _navigationStarted ? _navTopBar() : _topBar()),

          // Floating ETA + Distance card (always visible above sheet)
          if (!_navigationStarted)
            Positioned(
              top: MediaQuery.of(context).padding.top + 72,
              left: 14,
              right: 14,
              child: _FloatingEtaCard(
                etaLabel: _etaLabel,
                distanceLabel: _distanceLabel,
              ),
            ),

          if (_coordsSource == 'approx' && !_navigationStarted)
            Positioned(
              top: MediaQuery.of(context).padding.top + 156,
              left: 14,
              right: 14,
              child: const _ApproxBanner(),
            ),

          if (!_navigationStarted)
            Positioned(
              bottom: MediaQuery.of(context).size.height * 0.44 + 14,
              right: 16,
              child: _RoundIconButton(
                icon: Icons.my_location_rounded,
                onTap: _fitBounds,
              ),
            ),

          DraggableScrollableSheet(
            controller: _sheetCtrl,
            initialChildSize: 0.42,
            minChildSize: 0.18,
            maxChildSize: 0.88,
            snap: true,
            snapSizes: const [0.18, 0.42, 0.88],
            builder: (context, scrollController) {
              return _DetailsSheet(
                scrollController: scrollController,
                customerName: _customerName ?? 'Customer',
                customerPhone: _customerPhone,
                deliveryAddress: _deliveryAddress ?? '',
                addressLabel: widget.addressLabel,
                addressLandmark: widget.addressLandmark,
                shortOrderId: _shortOrderId,
                fullOrderId: widget.orderId,
                itemCount: _itemCount,
                orderTotal: _orderTotal,
                paymentMode: _paymentMode,
                isCod: _isCod,
                distanceLabel: _distanceLabel,
                etaLabel: _etaLabel,
                navigationStarted: _navigationStarted,
                arrived: _arrived,
                onStart: _startNavigation,
                onStop: _stopNavigation,
                onCall: _callCustomer,
                onCopyOrderId: _copyOrderId,
                onOpenExternalNav: _openExternalNav,
              );
            },
          ),
        ],
      ),
    );
  }

  // ── Top bars ──────────────────────────────────────────────────

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          _RoundIconButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _Brand.orange,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.local_shipping_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'OUT FOR DELIVERY',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 9,
                            color: _Brand.orange,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                        Text(
                          _shortOrderId,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: _Brand.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_customerPhone != null && _customerPhone!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    _RoundIconButton(
                      icon: Icons.call_rounded,
                      bg: _Brand.success,
                      fg: Colors.white,
                      size: 38,
                      iconSize: 18,
                      onTap: _callCustomer,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        decoration: BoxDecoration(
          color: _Brand.ink,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _Brand.orange,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.navigation_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        _etaLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 3,
                        height: 3,
                        decoration: const BoxDecoration(
                          color: Colors.white54,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _distanceLabel,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'To ${_customerName ?? 'customer'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontFamily: 'Poppins',
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: _stopNavigation,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'End',
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Loading & Error ───────────────────────────────────────────

  Widget _buildLoading() {
    return Scaffold(
      backgroundColor: _Brand.orange,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.local_shipping_rounded,
                color: _Brand.orange,
                size: 36,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Preparing your route',
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Locating customer and fastest path…',
              style: TextStyle(
                color: Colors.white70,
                fontFamily: 'Poppins',
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Scaffold(
      backgroundColor: _Brand.bg,
      appBar: AppBar(
        backgroundColor: _Brand.orange,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Delivery',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
        ),
      ),
      body: _ErrorView(
        message: _error!,
        onRetry: () {
          setState(() {
            _loading = true;
            _error = null;
          });
          _init();
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Floating ETA + Distance card (always visible at top)
// ─────────────────────────────────────────────────────────────

class _FloatingEtaCard extends StatelessWidget {
  const _FloatingEtaCard({required this.etaLabel, required this.distanceLabel});
  final String etaLabel;
  final String distanceLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _Brand.orangeSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.access_time_rounded,
              color: _Brand.orange,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Est. arrival',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  color: _Brand.muted,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
              Text(
                etaLabel,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  color: _Brand.ink,
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(width: 1, height: 28, color: _Brand.line),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Distance',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  color: _Brand.muted,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
              Text(
                distanceLabel,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  color: _Brand.ink,
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Details Sheet
// ─────────────────────────────────────────────────────────────

class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({
    required this.scrollController,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    required this.addressLabel,
    required this.addressLandmark,
    required this.shortOrderId,
    required this.fullOrderId,
    required this.itemCount,
    required this.orderTotal,
    required this.paymentMode,
    required this.isCod,
    required this.distanceLabel,
    required this.etaLabel,
    required this.navigationStarted,
    required this.arrived,
    required this.onStart,
    required this.onStop,
    required this.onCall,
    required this.onCopyOrderId,
    required this.onOpenExternalNav,
  });

  final ScrollController scrollController;
  final String customerName;
  final String? customerPhone;
  final String deliveryAddress;
  final String? addressLabel;
  final String? addressLandmark;
  final String shortOrderId;
  final String fullOrderId;
  final int? itemCount;
  final double? orderTotal;
  final String? paymentMode;
  final bool isCod;
  final String distanceLabel;
  final String etaLabel;
  final bool navigationStarted;
  final bool arrived;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onCall;
  final VoidCallback onCopyOrderId;
  final VoidCallback onOpenExternalNav;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 24,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: ListView(
        controller: scrollController,
        padding: EdgeInsets.zero,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 14),
              decoration: BoxDecoration(
                color: _Brand.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // ── ETA + Distance stat tiles ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.access_time_rounded,
                    label: 'ETA',
                    value: etaLabel,
                    accent: _Brand.orange,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.route_rounded,
                    label: 'DISTANCE',
                    value: distanceLabel,
                    accent: _Brand.routeBlue,
                  ),
                ),
              ],
            ),
          ),

          const _Divider(),

          // ── Order header ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ORDER',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 10,
                          color: _Brand.muted,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      GestureDetector(
                        onTap: onCopyOrderId,
                        child: Row(
                          children: [
                            Text(
                              shortOrderId,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                                color: _Brand.ink,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.content_copy_rounded,
                              size: 13,
                              color: _Brand.muted.withOpacity(0.8),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (paymentMode != null)
                  _PaymentPill(mode: paymentMode!, isCod: isCod),
              ],
            ),
          ),

          // ── Items + Total ──
          if (itemCount != null || orderTotal != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _Brand.bg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.shopping_bag_rounded,
                        color: _Brand.orange,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            itemCount != null
                                ? '${itemCount!} item${itemCount! == 1 ? '' : 's'}'
                                : 'Order items',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: _Brand.ink,
                            ),
                          ),
                          if (isCod)
                            const Text(
                              'Collect cash on delivery',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                color: _Brand.orange,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else
                            const Text(
                              'Payment received',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                color: _Brand.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (orderTotal != null)
                      Text(
                        '₹${orderTotal!.toStringAsFixed(orderTotal! % 1 == 0 ? 0 : 2)}',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          color: _Brand.ink,
                        ),
                      ),
                  ],
                ),
              ),
            ),

          const _Divider(),

          // ── Customer block ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'DELIVER TO',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    color: _Brand.muted,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _Brand.orange,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          _initials(customerName),
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            customerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: _Brand.ink,
                            ),
                          ),
                          if (customerPhone != null &&
                              customerPhone!.isNotEmpty)
                            Text(
                              customerPhone!,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: _Brand.muted,
                              ),
                            )
                          else
                            const Text(
                              'No phone on file',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: _Brand.muted,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (customerPhone != null && customerPhone!.isNotEmpty)
                      GestureDetector(
                        onTap: onCall,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _Brand.success,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: _Brand.success.withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.call_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Call',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Address card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _Brand.bg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _Brand.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: _Brand.orangeSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              size: 16,
                              color: _Brand.orange,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            addressLabel ?? 'Delivery Address',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: _Brand.ink,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        deliveryAddress.isNotEmpty
                            ? deliveryAddress
                            : 'Address not available',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          color: deliveryAddress.isNotEmpty
                              ? _Brand.inkSoft
                              : _Brand.muted,
                          height: 1.45,
                          fontStyle: deliveryAddress.isNotEmpty
                              ? FontStyle.normal
                              : FontStyle.italic,
                        ),
                      ),
                      if (addressLandmark != null &&
                          addressLandmark!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Landmark: $addressLandmark',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            color: _Brand.muted,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: GestureDetector(
              onTap: onOpenExternalNav,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _Brand.line),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: _Brand.routeBlue,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Open in Google Maps',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: _Brand.ink,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: _Brand.muted.withOpacity(0.7),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            child: _PrimaryCTA(
              navigationStarted: navigationStarted,
              arrived: arrived,
              onStart: onStart,
              onStop: onStop,
            ),
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

// ─────────────────────────────────────────────────────────────
// Smaller widgets
// ─────────────────────────────────────────────────────────────

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: _Brand.line);
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });
  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _Brand.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withOpacity(0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    color: _Brand.muted,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: _Brand.ink,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentPill extends StatelessWidget {
  const _PaymentPill({required this.mode, required this.isCod});
  final String mode;
  final bool isCod;

  @override
  Widget build(BuildContext context) {
    final bg = isCod ? _Brand.orange : _Brand.success;
    final label = isCod ? 'COD' : 'PAID';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCod ? Icons.payments_rounded : Icons.verified_rounded,
            size: 13,
            color: Colors.white,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryCTA extends StatelessWidget {
  const _PrimaryCTA({
    required this.navigationStarted,
    required this.arrived,
    required this.onStart,
    required this.onStop,
  });

  final bool navigationStarted;
  final bool arrived;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    if (arrived) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: _Brand.success.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _Brand.success.withOpacity(0.4)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, color: _Brand.success, size: 22),
            SizedBox(width: 8),
            Text(
              'Arrived at destination',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: _Brand.success,
              ),
            ),
          ],
        ),
      );
    }

    if (navigationStarted) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: _Brand.ink,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 0,
          ),
          icon: const Icon(Icons.stop_rounded, size: 20),
          label: const Text(
            'End Navigation',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          onPressed: onStop,
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _Brand.orange,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
        onPressed: onStart,
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.navigation_rounded, size: 20),
            SizedBox(width: 8),
            Text(
              'Start Navigation',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 15,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.onTap,
    this.bg = Colors.white,
    this.fg = _Brand.ink,
    this.size = 44,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color bg;
  final Color fg;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, color: fg, size: iconSize),
      ),
    );
  }
}

class _ApproxBanner extends StatelessWidget {
  const _ApproxBanner();
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF1C84B)),
      ),
      child: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFB07A00)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Approximate location — call customer to confirm.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: Color(0xFF7A5500),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Map pins
// ─────────────────────────────────────────────────────────────

class _AgentPin extends StatelessWidget {
  const _AgentPin();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: _Brand.orange,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10)],
      ),
      child: const Icon(
        Icons.delivery_dining_rounded,
        color: Colors.white,
        size: 24,
      ),
    );
  }
}

class _NavigationPin extends StatelessWidget {
  const _NavigationPin({required this.bearing});
  final double bearing;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: bearing * math.pi / 180,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: _Brand.orange,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12)],
        ),
        child: const Icon(
          Icons.navigation_rounded,
          color: Colors.white,
          size: 26,
        ),
      ),
    );
  }
}

class _CustomerPin extends StatelessWidget {
  const _CustomerPin({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 140),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _Brand.ink,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(color: Colors.black38, blurRadius: 6),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.person_rounded,
                  color: _Brand.orange,
                  size: 12,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Poppins',
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _Brand.orange,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [
                  BoxShadow(color: Colors.black38, blurRadius: 6),
                ],
              ),
            ),
            const Icon(
              Icons.location_on_rounded,
              color: Colors.white,
              size: 22,
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Error view
// ─────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: _Brand.danger.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 38,
                color: _Brand.danger,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Something went wrong',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: _Brand.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: _Brand.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 220,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _Brand.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text(
                  'Retry',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
