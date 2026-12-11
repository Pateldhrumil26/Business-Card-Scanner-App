import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/expo_finder/models/expo_model.dart';
import 'package:frontend/features/expo_finder/services/expo_service.dart';
import 'package:frontend/features/expo_finder/widgets/expo_status_badge.dart';

/// Interactive India Venue Map View plotting Indian business expos by latitude/longitude
/// across India's geographic bounding box (6.5°N–37.0°N, 68.0°E–97.5°E),
/// paired with one-tap Google Maps navigation.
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
  ExpoModel? _selectedExpo;

  static const double _minLat = 6.5;
  static const double _maxLat = 37.0;
  static const double _minLng = 68.0;
  static const double _maxLng = 97.5;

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

  @override
  Widget build(BuildContext context) {
    final pinned = widget.expos.where((e) => e.hasCoordinates).toList();
    final active = _selectedExpo;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        children: [
          // Interactive India Venue Coordinate Map Canvas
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
                  InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 3.5,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final h = constraints.maxHeight;
                        return Stack(
                          children: [
                            CustomPaint(
                              size: Size(w, h),
                              painter: _IndiaMapGridPainter(),
                            ),
                            ...pinned.map((expo) {
                              final lat = expo.latitude!.clamp(_minLat, _maxLat);
                              final lng = expo.longitude!.clamp(_minLng, _maxLng);
                              final x =
                                  ((lng - _minLng) / (_maxLng - _minLng)) * w;
                              final y =
                                  ((_maxLat - lat) / (_maxLat - _minLat)) * h;
                              final isSelected = active?.id == expo.id;
                              final color = _pinColor(expo.liveStatus);

                              return Positioned(
                                left: (x - 24).clamp(6.0, w - 88),
                                top: (y - 16).clamp(6.0, h - 36),
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedExpo = expo),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFF0F172A)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: color,
                                        width: isSelected ? 2 : 1.4,
                                      ),
                                      boxShadow: AppColors.cardShadow,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          LucideIcons.mapPin,
                                          size: 12,
                                          color: isSelected
                                              ? Colors.white
                                              : color,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          expo.city.isNotEmpty
                                              ? expo.city
                                              : 'India',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: isSelected
                                                ? Colors.white
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        );
                      },
                    ),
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
                ],
              ),
            ),
          ),

          // Selected Pin Preview Card + Google Maps Launch
          if (active != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ExpoStatusBadge(status: active.liveStatus, compact: true),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${active.formattedDateRange} (IST)',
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
                    active.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    active.fullVenueAddress,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Helpers.launchWeb(
                            context,
                            ExpoService.buildGoogleMapsUrl(active),
                          ),
                          icon: const Icon(LucideIcons.mapPin, size: 14),
                          label: const Text(
                            'Google Maps',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => widget.onOpenDetails(active),
                          icon: const Icon(LucideIcons.eye, size: 14),
                          label: const Text(
                            'Expo Details',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          // Quick horizontal Indian city selector
          if (widget.expos.length > 1) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.expos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final item = widget.expos[idx];
                  final sel = item.id == active?.id;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedExpo = item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sel ? AppColors.brandBlue : AppColors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: sel ? AppColors.brandBlue : AppColors.border,
                        ),
                      ),
                      child: Text(
                        item.city.isNotEmpty ? item.city : item.name,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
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

class _IndiaMapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFBFDBFE).withValues(alpha: 0.50)
      ..strokeWidth = 1.0;

    for (int i = 1; i < 6; i++) {
      final y = (size.height / 6) * i;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (int i = 1; i < 6; i++) {
      final x = (size.width / 6) * i;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    // Stylized India polygon mapped to (68°E..97.5°E, 6.5°N..37°N)
    Offset pt(double lat, double lng) {
      final x = ((lng - 68.0) / (97.5 - 68.0)) * size.width;
      final y = ((37.0 - lat) / (37.0 - 6.5)) * size.height;
      return Offset(x, y);
    }

    final indiaOutline = [
      pt(35.5, 74.5), // North J&K / Ladakh
      pt(34.5, 78.5),
      pt(31.0, 79.5), // Uttarakhand
      pt(28.5, 81.0), // UP / Nepal border
      pt(27.0, 88.5), // Sikkim
      pt(28.2, 96.5), // Arunachal East
      pt(24.0, 94.0), // Northeast
      pt(22.0, 88.5), // West Bengal coast
      pt(19.8, 85.8), // Odisha
      pt(16.5, 82.2), // Andhra coast
      pt(13.0, 80.3), // Chennai
      pt(8.1, 77.5),  // Kanyakumari
      pt(10.0, 76.2), // Kerala
      pt(15.4, 73.8), // Goa
      pt(19.0, 72.8), // Mumbai
      pt(21.1, 72.7), // Surat
      pt(20.8, 70.4), // Saurashtra
      pt(22.8, 69.0), // Kutch
      pt(24.5, 71.0), // Rajasthan West
      pt(27.5, 70.5), // Jaisalmer
      pt(30.5, 74.0), // Punjab
      pt(33.5, 74.0),
    ];

    final path = Path()..moveTo(indiaOutline.first.dx, indiaOutline.first.dy);
    for (int i = 1; i < indiaOutline.length; i++) {
      path.lineTo(indiaOutline[i].dx, indiaOutline[i].dy);
    }
    path.close();

    final fillPaint = Paint()
      ..color = const Color(0xFFDBEAFE)
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = const Color(0xFF93C5FD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
