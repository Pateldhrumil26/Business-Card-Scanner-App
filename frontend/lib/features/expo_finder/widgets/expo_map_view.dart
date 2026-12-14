import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';
import 'package:frontend/features/expo_finder/services/expo_service.dart';
import 'package:frontend/features/expo_finder/widgets/expo_status_badge.dart';

/// Interactive India Map View plotting Indian business expos by latitude/longitude
/// on real zoomable street/city map tiles, paired with Google Maps navigation.
class ExpoMapView extends StatefulWidget {
  final List<ExpoModel> expos;
  final ValueChanged<ExpoModel> onOpenDetails;

  const ExpoMapView({
    super.key,
    required this.expos,
    required this.onOpenDetails,
  });

  @override
  State<ExpoMapView> createState() => _ExpoMapViewState();
}

class _ExpoMapViewState extends State<ExpoMapView> {
  static const LatLng _indiaCenter = LatLng(22.5, 79.0);
  static const double _indiaZoom = 4.4;

  final MapController _mapController = MapController();
  ExpoModel? _selectedExpo;

  @override
  void initState() {
    super.initState();
    if (widget.expos.isNotEmpty) {
      _selectedExpo = widget.expos.first;
    }
  }

  @override
  void didUpdateWidget(covariant ExpoMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedExpo == null ||
        !widget.expos.any((e) => e.id == _selectedExpo!.id)) {
      _selectedExpo = widget.expos.isNotEmpty ? widget.expos.first : null;
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Color _pinColor(ExpoLiveStatus status) {
    switch (status) {
      case ExpoLiveStatus.ongoing:
        return AppColors.green;
      case ExpoLiveStatus.upcoming:
        return AppColors.brandBlue;
      case ExpoLiveStatus.closed:
        return AppColors.textSecondary;
    }
  }

  static const Map<String, LatLng> _indianCityCoords = {
    'ahmedabad': LatLng(23.0225, 72.5714),
    'surat': LatLng(21.1702, 72.8311),
    'vadodara': LatLng(22.3072, 73.1812),
    'rajkot': LatLng(22.3039, 70.8022),
    'mumbai': LatLng(19.0760, 72.8777),
    'pune': LatLng(18.5204, 73.8567),
    'nagpur': LatLng(21.1458, 79.0882),
    'new delhi': LatLng(28.6139, 77.2090),
    'delhi': LatLng(28.6139, 77.2090),
    'greater noida': LatLng(28.4744, 77.5040),
    'noida': LatLng(28.5355, 77.3910),
    'gurugram': LatLng(28.4595, 77.0266),
    'gurgaon': LatLng(28.4595, 77.0266),
    'faridabad': LatLng(28.4089, 77.3178),
    'bengaluru': LatLng(12.9716, 77.5946),
    'bangalore': LatLng(12.9716, 77.5946),
    'hyderabad': LatLng(17.3850, 78.4867),
    'chennai': LatLng(13.0827, 80.2707),
    'coimbatore': LatLng(11.0168, 76.9558),
    'kolkata': LatLng(22.5726, 88.3639),
    'jaipur': LatLng(26.9124, 75.7873),
    'indore': LatLng(22.7196, 75.8577),
    'kochi': LatLng(9.9312, 76.2673),
    'goa': LatLng(15.2993, 74.1240),
    'chandigarh': LatLng(30.7333, 76.7794),
    'lucknow': LatLng(26.8467, 80.9462),
    'bhopal': LatLng(23.2599, 77.4126),
  };

  List<({ExpoModel expo, LatLng point})> _buildResolvedPins() {
    final cityCounts = <String, int>{};
    final out = <({ExpoModel expo, LatLng point})>[];

    for (final expo in widget.expos) {
      LatLng? base;
      if (expo.hasCoordinates) {
        base = LatLng(expo.latitude!, expo.longitude!);
      } else {
        final hay = '${expo.city} ${expo.venueName} ${expo.state} ${expo.name}'.toLowerCase();
        for (final entry in _indianCityCoords.entries) {
          if (hay.contains(entry.key)) {
            base = entry.value;
            break;
          }
        }
        base ??= _indiaCenter;
      }

      final key = '${base.latitude.toStringAsFixed(2)},${base.longitude.toStringAsFixed(2)}';
      final idx = cityCounts[key] ?? 0;
      cityCounts[key] = idx + 1;

      // Slight spiral offset when multiple expos share the exact same city center
      final latOffset = idx == 0 ? 0.0 : ((idx % 2 == 0 ? 1 : -1) * 0.025 * ((idx + 1) ~/ 2));
      final lngOffset = idx == 0 ? 0.0 : ((idx % 3 == 0 ? -1 : 1) * 0.025 * ((idx + 1) ~/ 2));
      out.add((
        expo: expo,
        point: LatLng(base.latitude + latOffset, base.longitude + lngOffset),
      ));
    }
    return out;
  }

  void _selectExpo(ExpoModel expo, LatLng point, {bool showSheet = true}) {
    setState(() => _selectedExpo = expo);
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(point, currentZoom < 7.0 ? 8.5 : currentZoom);
    if (showSheet) {
      _showPinBottomSheet(expo);
    }
  }

  void _showPinBottomSheet(ExpoModel expo) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      barrierColor: const Color(0x550F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  ExpoStatusBadge(status: expo.liveStatus, compact: true),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${expo.formattedDateRange} (IST)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                expo.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                expo.fullVenueAddress,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Helpers.launchWeb(
                        context,
                        ExpoService.buildGoogleMapsUrl(expo),
                      ),
                      icon: const Icon(LucideIcons.mapPin, size: 14),
                      label: const Text('Google Maps', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        widget.onOpenDetails(expo);
                      },
                      icon: const Icon(LucideIcons.eye, size: 14),
                      label: const Text('Expo Details', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _resetIndiaView() {
    _mapController.move(_indiaCenter, _indiaZoom);
  }

  void _zoomBy(double delta) {
    final cam = _mapController.camera;
    final nextZoom = (cam.zoom + delta).clamp(3.5, 17.5);
    _mapController.move(cam.center, nextZoom);
  }

  @override
  Widget build(BuildContext context) {
    final pinned = _buildResolvedPins();
    final active = _selectedExpo;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        children: [
          // Real Interactive Map with Street/City Tiles & Venue Pins
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _indiaCenter,
                      initialZoom: _indiaZoom,
                      minZoom: 3.5,
                      maxZoom: 18.0,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName:
                            'com.businesscard.scanner.frontend',
                      ),
                      MarkerLayer(
                        markers: pinned.map((entry) {
                          final expo = entry.expo;
                          final point = entry.point;
                          final isSelected = active?.id == expo.id;
                          final color = _pinColor(expo.liveStatus);

                          return Marker(
                            point: point,
                            width: 132,
                            height: 36,
                            child: GestureDetector(
                              onTap: () => _selectExpo(expo, point),
                              child: Center(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected ? color : Colors.white,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: color,
                                      width: isSelected ? 2 : 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.16),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        LucideIcons.mapPin,
                                        size: 12,
                                        color:
                                            isSelected ? Colors.white : color,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          expo.city.isNotEmpty
                                              ? expo.city
                                              : expo.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: isSelected
                                                ? Colors.white
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),

                  // India Map Title & Legend Pill
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'INDIA',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: AppColors.brandBlue,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _legendDot(AppColors.green, 'Ongoing'),
                          const SizedBox(width: 8),
                          _legendDot(AppColors.brandBlue, 'Upcoming'),
                          const SizedBox(width: 8),
                          _legendDot(AppColors.textSecondary, 'Closed'),
                        ],
                      ),
                    ),
                  ),

                  // Zoom In / Zoom Out / Reset India Controls
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Column(
                      children: [
                        _mapControlButton(
                          icon: LucideIcons.plus,
                          tooltip: 'Zoom In',
                          onTap: () => _zoomBy(1.2),
                        ),
                        const SizedBox(height: 6),
                        _mapControlButton(
                          icon: LucideIcons.minus,
                          tooltip: 'Zoom Out',
                          onTap: () => _zoomBy(-1.2),
                        ),
                        const SizedBox(height: 6),
                        _mapControlButton(
                          icon: LucideIcons.locateFixed,
                          tooltip: 'Reset India View',
                          onTap: _resetIndiaView,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

        ],
      ),
    );
  }

  Widget _mapControlButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.95),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.border),
        ),
        elevation: 2,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 16, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
