import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
// `show` mencegah bentrok `Path` latlong2 dengan `Path` dart:ui.
import 'package:latlong2/latlong.dart' show LatLng;

import '../app/theme.dart';
import '../utils/validators.dart';
import 'actions.dart';
import 'common.dart';

const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _userAgent = 'com.temukos.temu_kos';

/// Atribusi OpenStreetMap yang menaut ke halaman hak ciptanya.
class OsmCredit extends StatelessWidget {
  const OsmCredit({super.key});
  @override
  Widget build(BuildContext context) => TextLink(
        label: '© OpenStreetMap contributors',
        size: 10,
        color: AppColors.subtle,
        onTap: () => openExternal('https://www.openstreetmap.org/copyright'),
      );
}

/// Penanda hitam dengan titik putih (sama dengan pin peta HTML).
class MapPin extends StatelessWidget {
  const MapPin({super.key});
  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size(32, 40), painter: _PinPainter());
}

class _PinPainter extends CustomPainter {
  const _PinPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * .44;
    final cx = w / 2;
    final cy = r + 2;
    final path = Path()
      ..moveTo(cx, h)
      ..cubicTo(cx - r * .3, h - r * .45, cx - r, cy + r * .7, cx - r, cy)
      ..arcToPoint(Offset(cx + r, cy), radius: Radius.circular(r))
      ..cubicTo(cx + r, cy + r * .7, cx + r * .3, h - r * .45, cx, h)
      ..close();
    canvas.drawShadow(path, Colors.black, 3, false);
    canvas.drawPath(path, Paint()..color = AppColors.inkStrong);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(Offset(cx, cy), r * .3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Peta lokasi pada Detail Kos/Kos Saya (CRI-8). Memerlukan internet.
class KosLocationMap extends StatelessWidget {
  const KosLocationMap({super.key, required this.latitude, required this.longitude, this.height = 210});
  final double latitude;
  final double longitude;
  final double height;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(latitude, longitude);
    // RepaintBoundary: tile peta tidak ikut digambar ulang setiap frame scroll.
    return RepaintBoundary(child: Container(
      decoration: BoxDecoration(
        color: AppColors.muted,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE9E9E9)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: height,
            child: Semantics(
              label: 'Peta lokasi kos',
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: point,
                  initialZoom: 15.5,
                  minZoom: 8,
                  maxZoom: 18,
                  backgroundColor: AppColors.muted,
                  // Peta dapat digeser & di-zoom (tanpa rotasi). Geseran yang
                  // dimulai di atas peta menggeser peta, bukan halaman.
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.drag |
                        InteractiveFlag.flingAnimation |
                        InteractiveFlag.pinchMove |
                        InteractiveFlag.pinchZoom |
                        InteractiveFlag.doubleTapZoom,
                  ),
                ),
                children: [
                  TileLayer(urlTemplate: _tileUrl, userAgentPackageName: _userAgent),
                  MarkerLayer(markers: [
                    Marker(point: point, width: 32, height: 40, alignment: Alignment.topCenter, child: const MapPin()),
                  ]),
                ],
              ),
            ),
          ),
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE9E9E9)))),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const OsmCredit(),
              Text(
                'Memerlukan internet. Jika peta belum tampil, gunakan Google Maps di bawah.',
                style: T.s(10, color: AppColors.subtle, height: 16),
              ),
            ]),
          ),
        ],
      ),
    ));
  }
}

/// Pemilih titik lokasi pada form kos (KOS-5): ketuk peta untuk memasang
/// atau memindahkan pin; tombol +/− untuk zoom. Titik di luar Bali ditolak.
class MapPicker extends StatefulWidget {
  const MapPicker({super.key, required this.point, required this.onChanged, required this.onInvalid});
  final LatLng? point;
  final ValueChanged<LatLng> onChanged;
  final VoidCallback onInvalid;

  @override
  State<MapPicker> createState() => MapPickerState();
}

class MapPickerState extends State<MapPicker> {
  final MapController _controller = MapController();
  bool _ready = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Memusatkan peta ke titik (mis. setelah koordinat diketik manual).
  void recenter(LatLng point) {
    if (!_ready) return;
    _controller.move(point, _controller.camera.zoom < 13 ? 15 : _controller.camera.zoom);
  }

  void _zoom(double delta) {
    if (!_ready) return;
    final camera = _controller.camera;
    _controller.move(widget.point ?? camera.center, (camera.zoom + delta).clamp(8, 18).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.point ?? const LatLng(-8.5, 115.12);
    return Container(
      height: 240,
      decoration: BoxDecoration(
        color: AppColors.placeholder,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: AppColors.border2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: 'Pilih titik kos di peta Bali. Ketuk peta untuk memasang pin.',
              child: FlutterMap(
                mapController: _controller,
                options: MapOptions(
                  initialCenter: initial,
                  initialZoom: widget.point != null ? 14 : 9,
                  minZoom: 8,
                  maxZoom: 18,
                  backgroundColor: AppColors.placeholder,
                  cameraConstraint: CameraConstraint.containCenter(
                    bounds: LatLngBounds(
                      const LatLng(Ref.latMin, Ref.lngMin),
                      const LatLng(Ref.latMax, Ref.lngMax),
                    ),
                  ),
                  onMapReady: () => _ready = true,
                  onTap: (_, point) {
                    if (V.validPoint(point.latitude, point.longitude)) {
                      widget.onChanged(point);
                    } else {
                      widget.onInvalid();
                    }
                  },
                ),
                children: [
                  ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0, 0, 0, 1, 0,
                    ]),
                    child: TileLayer(urlTemplate: _tileUrl, userAgentPackageName: _userAgent),
                  ),
                  if (widget.point != null)
                    MarkerLayer(markers: [
                      Marker(
                        point: widget.point!,
                        width: 32,
                        height: 40,
                        alignment: Alignment.topCenter,
                        child: const MapPin(),
                      ),
                    ]),
                ],
              ),
            ),
          ),
          Positioned(
            right: 12,
            top: 12,
            child: Column(
              children: [
                CircleIconButton(
                  icon: 'plus',
                  size: 40,
                  iconSize: 18,
                  label: 'Perbesar peta',
                  background: Colors.white,
                  border: AppColors.border,
                  onPressed: () => _zoom(1),
                ),
                const SizedBox(height: 4),
                Semantics(
                  button: true,
                  label: 'Perkecil peta',
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _zoom(-1),
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Center(child: Text('−', style: T.s(20, color: AppColors.inkStrong))),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
