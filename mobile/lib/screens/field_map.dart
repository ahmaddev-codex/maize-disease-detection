import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../design_system/field_ui.dart';
import '../models/scan_record.dart';
import 'scan_row.dart';

/// The checks that have a place, pinned where the photo was taken.
class FieldMap extends StatefulWidget {
  const FieldMap({super.key, required this.scans});
  final List<ScanRecord> scans;

  @override
  State<FieldMap> createState() => _FieldMapState();
}

class _FieldMapState extends State<FieldMap> {
  final _controller = MapController();
  int? _selectedId;
  bool _tilesMissing = false;

  static LatLng _point(ScanRecord s) => LatLng(s.latitude!, s.longitude!);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final placed = widget.scans.where((s) => s.latitude != null && s.longitude != null).toList();
    if (placed.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Block(
            color: UiColors.unsure,
            child: Text(
              'No leaves on the map yet. Turn on location for this app in your phone’s '
              'settings, then check a leaf in the field.',
              style: UiText.body.copyWith(color: UiColors.ink),
            ),
          ),
        ],
      );
    }

    final selected = placed.firstWhere((s) => s.id == _selectedId, orElse: () => placed.first);
    // On a short map the pins need the room more than the key does: each pin
    // already carries its icon.
    final short = MediaQuery.sizeOf(context).height < 740;
    final everything = CameraFit.coordinates(
      coordinates: placed.map(_point).toList(),
      padding: EdgeInsets.fromLTRB(60, 80, 60, short ? 150 : 190),
      maxZoom: 17,
    );

    return ColoredBox(
      color: c.soft,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _controller,
            options: MapOptions(initialCameraFit: everything, backgroundColor: c.soft),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.ahmaddev.maizeguard',
                errorTileCallback: (_, __, ___) {
                  if (mounted && !_tilesMissing) setState(() => _tilesMissing = true);
                },
              ),
              MarkerLayer(
                markers: [
                  // The selected pin is drawn last, so it is never hidden.
                  for (final scan in [...placed.where((s) => s != selected), selected])
                    Marker(
                      width: 52,
                      height: 52,
                      point: _point(scan),
                      child: _Pin(
                        status: scan.status,
                        selected: scan == selected,
                        onTap: () => setState(() => _selectedId = scan.id),
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            left: 16,
            right: 16,
            top: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (_tilesMissing) ...[
                  Block(
                    color: UiColors.unsure,
                    child: Text(
                      short
                          ? 'No internet, so no map picture.'
                          : 'No internet, so the map picture is missing. Your leaves are still '
                              'in the right place.',
                      style: UiText.label.copyWith(color: UiColors.ink),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                RoundButton(
                  icon: 'target-linear',
                  label: 'Show all leaves',
                  onPressed: () {
                    setState(() => _tilesMissing = false); // the tiles are tried again
                    _controller.fitCamera(everything);
                  },
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!short) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final s in LeafStatus.values)
                        if (placed.any((r) => r.status == s))
                          StatusChip(icon: s.icon, label: s.word),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Block(
                  color: c.canvas,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: ScanRow(scan: selected),
                ),
                // Required by the OpenStreetMap licence.
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: c.canvas,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: UiText.tab.copyWith(color: c.textSecondary),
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

/// Square for sick and round for the rest, so colour is not the only sign.
class _Pin extends StatelessWidget {
  const _Pin({required this.status, required this.selected, required this.onTap});
  final LeafStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '${status.word} leaf',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: status.block,
              borderRadius: BorderRadius.circular(status == LeafStatus.sick ? 16 : 26),
              border: Border.all(color: selected ? UiColors.ink : Colors.white, width: 4),
              boxShadow: [
                const BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3)),
                // Keeps the black ring visible on a dark background.
                if (selected) const BoxShadow(color: Colors.white, spreadRadius: 3),
              ],
            ),
            child: SolarIcon(status.icon, color: UiColors.ink),
          ),
        ),
      );
}
