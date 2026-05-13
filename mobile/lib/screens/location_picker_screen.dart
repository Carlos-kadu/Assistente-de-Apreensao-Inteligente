import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../widgets/agent_location_map.dart';
import '../widgets/app_map_marker.dart';

class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({
    super.key,
    this.initialLocation,
  });

  final LatLng? initialLocation;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen>
    with AgentLocationMapMixin<LocationPickerScreen> {
  LatLng? _selectedLocation;
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLocation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      promptForAgentLocationOnFirstMapOpen(
        mapController: _mapController,
        zoom: 13,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    const defaultLocation = LatLng(-15.7938, -47.8827); // Brasília

    return Scaffold(
      appBar: AppBar(
        title: const Text('Selecionar Localização',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _selectedLocation),
            child: const Text('CONFIRMAR',
                style: TextStyle(fontWeight: FontWeight.bold, color: pcdfGold)),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLocation ?? defaultLocation,
              initialZoom: 13,
              onTap: (tapPosition, point) {
                setState(() => _selectedLocation = point);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName:
                    'com.example.apreensao_inteligente_mobile',
              ),
              MarkerLayer(
                markers: [
                  if (_selectedLocation != null)
                    Marker(
                      point: _selectedLocation!,
                      width: AppMapMarker.width,
                      height: AppMapMarker.height,
                      alignment: Alignment.bottomCenter,
                      rotate: false,
                      child: const AppMapMarker(),
                    ),
                  ...buildAgentLocationMarkers(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(agentLocationInfo.toUpperCase())),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          buildAgentLocationWarningBanner(),
          Positioned(
            right: 16,
            bottom: 80,
            child: Column(
              children: [
                FloatingActionButton(
                  heroTag: 'zoom_in',
                  mini: true,
                  backgroundColor: Colors.white,
                  onPressed: () => _mapController.move(
                      _mapController.camera.center,
                      _mapController.camera.zoom + 1),
                  child: const Icon(Icons.add, color: Colors.black87),
                ),
                const SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'zoom_out',
                  mini: true,
                  backgroundColor: Colors.white,
                  onPressed: () => _mapController.move(
                      _mapController.camera.center,
                      _mapController.camera.zoom - 1),
                  child: const Icon(Icons.remove, color: Colors.black87),
                ),
                const SizedBox(height: 8),
                buildAgentLocationControl(
                    mapController: _mapController, zoom: 15),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'recenter',
        backgroundColor: Colors.white,
        onPressed: () {
          _mapController.move(_selectedLocation ?? defaultLocation, 13);
        },
        child: const Icon(Icons.my_location, color: pcdfGold),
      ),
    );
  }
}
