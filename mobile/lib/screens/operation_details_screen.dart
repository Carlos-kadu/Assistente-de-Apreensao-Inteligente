import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_client.dart';
import 'operation_approval_permissions_screen.dart';
import 'operation_seizure_records_screen.dart';
import 'operation_teams_screen.dart';
import 'operation_suspects_screen.dart';
import 'seizure_record_editor_screen.dart';

class LeafletMarker extends StatelessWidget {
  final Color color;
  const LeafletMarker({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        // Sombra projetada (Efeito 3D)
        Positioned(
          bottom: 4,
          right: -8,
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.skewX(-0.5)..scale(1.1, 0.4),
            child: Icon(Icons.location_on, color: Colors.black.withOpacity(0.2), size: 40),
          ),
        ),
        // Corpo do Pin
        Icon(Icons.location_on, color: color, size: 45),
        // Círculo interno com profundidade
        Positioned(
          top: 7,
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              gradient: RadialGradient(
                colors: [Colors.white, Colors.grey.shade300],
                center: const Alignment(-0.2, -0.2),
              ),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 1, spreadRadius: 0.5)
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class OperationDetailsScreen extends StatefulWidget {
  const OperationDetailsScreen({
    super.key,
    required this.operationId,
    required this.apiClient,
  });

  final int operationId;
  final ApiClient apiClient;

  @override
  State<OperationDetailsScreen> createState() => _OperationDetailsScreenState();
}

class _OperationDetailsScreenState extends State<OperationDetailsScreen> {
  Map<String, dynamic>? _operation;
  bool _loading = true;
  final MapController _mapController = MapController();
  LatLng? _selectedMarkerPos;
  String? _selectedMarkerInfo;
  int _seizureRecordsCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        widget.apiClient.getOperation(widget.operationId),
        widget.apiClient.listSeizureRecords(operationId: widget.operationId),
      ]);
      final data = results[0] as Map<String, dynamic>;
      final seizureRecords = results[1] as List<Map<String, dynamic>>;
      setState(() {
        _operation = data;
        _seizureRecordsCount = seizureRecords.length;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ERRO AO CARREGAR DETALHES: $e'.toUpperCase()),
        ),
      );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: pcdfGold)));
    if (_operation == null)
      return const Scaffold(
        body: Center(
          child: Text(
            'OPERAÇÃO NÃO ENCONTRADA',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1),
          ),
        ),
      );

    final lat = double.tryParse(_operation!['latitude']?.toString() ?? '');
    final lon = double.tryParse(_operation!['longitude']?.toString() ?? '');
    final operationPos = (lat != null && lon != null) ? LatLng(lat, lon) : null;
    final suspects = (_operation!['operation_suspects'] as List? ?? []);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _operation!['name'].toString().toUpperCase(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchDetails,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 104),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 1),
            _buildMap(operationPos, suspects, pcdfGold),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DESCRIÇÃO DA OPERAÇÃO',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _operation!['description'] ?? 'SEM DESCRIÇÃO DETALHADA.',
                    style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.6),
                  ),
                  const SizedBox(height: 40),
                  const Text(
                    'GERENCIAMENTO OPERACIONAL',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 8),
                  _buildFlatMenuAction(
                    title: 'Gestão de Autos',
                    subtitle: '$_seizureRecordsCount AUTOS DE APREENSÃO',
                    icon: Icons.assignment_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OperationSeizureRecordsScreen(
                          operationId: widget.operationId,
                          apiClient: widget.apiClient,
                        ),
                      ),
                    ).then((_) => _fetchDetails()),
                  ),
                  const Divider(height: 1, color: Color(0xFFEEEEEE)),
                  _buildFlatMenuAction(
                    title: 'Gestão de Equipes',
                    subtitle: '${(_operation!['teams'] as List? ?? []).length} EQUIPES OPERACIONAIS',
                    icon: Icons.groups_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OperationTeamsScreen(
                          operationId: widget.operationId,
                          apiClient: widget.apiClient,
                        ),
                      ),
                    ).then((_) => _fetchDetails()),
                  ),
                  const Divider(height: 1, color: Color(0xFFEEEEEE)),
                  _buildFlatMenuAction(
                    title: 'Gestão de Suspeitos',
                    subtitle: '${suspects.length} ALVOS IDENTIFICADOS',
                    icon: Icons.person_search_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OperationSuspectsScreen(
                          operationId: widget.operationId,
                          apiClient: widget.apiClient,
                        ),
                      ),
                    ).then((_) => _fetchDetails()),
                  ),
                  const Divider(height: 1, color: Color(0xFFEEEEEE)),
                  _buildFlatMenuAction(
                    title: 'Permissões de Aprovação',
                    subtitle: 'AUTOS: CONCEDER/REVOGAR POR OPERAÇÃO',
                    icon: Icons.verified_user_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OperationApprovalPermissionsScreen(
                          operationId: widget.operationId,
                          apiClient: widget.apiClient,
                        ),
                      ),
                    ).then((_) => _fetchDetails()),
                  ),
                  const Divider(height: 1, color: Color(0xFFEEEEEE)),
                ],
              ),
            ),
          ],
        ),
      ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SeizureRecordEditorScreen(
                  apiClient: widget.apiClient,
                  operationId: widget.operationId,
                ),
              ),
            );
            if (mounted) {
              await _fetchDetails();
            }
          },
        label: const Text('NOVO AUTO', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        icon: const Icon(Icons.assignment_add),
        backgroundColor: pcdfGold,
        elevation: 4,
      ),
    );
  }

  Widget _buildFlatMenuAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 0),
      leading: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F5F7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: const Color(0xFFBEA55A), size: 24),
      ),
      title: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: Colors.black,
          letterSpacing: 1.1,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          subtitle.toUpperCase(),
          style: const TextStyle(color: Colors.grey, fontSize: 10, letterSpacing: 1.0),
        ),
      ),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFFEEEEEE)),
    );
  }

  Widget _buildMap(LatLng? operationPos, List suspects, Color gold) {
    return SizedBox(
      height: 300,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: operationPos ?? const LatLng(-15.7942, -47.8822),
              initialZoom: 13,
              onTap: (_, __) => setState(() {
                _selectedMarkerPos = null;
                _selectedMarkerInfo = null;
              }),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.pcdf.apreensao_inteligente',
              ),
              MarkerLayer(
                markers: [
                  if (operationPos != null)
                    Marker(
                      point: operationPos,
                      width: 45,
                      height: 45,
                      alignment: Alignment.bottomCenter,
                      child: GestureDetector(
                        onTap: () => _showMarkerInfo('Operação: ${_operation!['name']}', operationPos),
                        child: LeafletMarker(color: gold),
                      ),
                    ),
                  ...suspects.where((s) => s['latitude'] != null && s['longitude'] != null).map((s) {
                    final sPos = LatLng(
                      double.parse(s['latitude'].toString()),
                      double.parse(s['longitude'].toString()),
                    );
                    return Marker(
                      point: sPos,
                      width: 45,
                      height: 45,
                      alignment: Alignment.bottomCenter,
                      child: GestureDetector(
                        onTap: () => _showMarkerInfo('Suspeito: ${s['name']}\nApelido: ${s['nickname'] ?? 'N/A'}', sPos),
                        child: LeafletMarker(color: Colors.red),
                      ),
                    );
                  }),
                  if (_selectedMarkerPos != null && _selectedMarkerInfo != null)
                    Marker(
                      point: _selectedMarkerPos!,
                      width: 230,
                      height: 200,
                      alignment: Alignment.bottomCenter,
                      child: _buildMarkerPopup(),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            right: 8,
            top: 8,
            child: Column(
              children: [
                _buildMapControl(
                  icon: Icons.add,
                  onPressed: () => _mapController.move(_mapController.camera.center, _mapController.camera.zoom + 1),
                ),
                const SizedBox(height: 4),
                _buildMapControl(
                  icon: Icons.remove,
                  onPressed: () => _mapController.move(_mapController.camera.center, _mapController.camera.zoom - 1),
                ),
                const SizedBox(height: 8),
                _buildMapControl(
                  icon: Icons.fullscreen,
                  onPressed: () => _openFullScreenMap(operationPos, suspects, gold),
                ),
                const SizedBox(height: 4),
                _buildMapControl(
                  icon: Icons.my_location,
                  onPressed: () => _mapController.move(operationPos ?? const LatLng(-15.7942, -47.8822), 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapControl({required IconData icon, required VoidCallback onPressed}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4),
        ],
      ),
      child: IconButton(
        icon: Icon(icon, color: Colors.black87, size: 20),
        onPressed: onPressed,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: EdgeInsets.zero,
      ),
    );
  }

  void _openFullScreenMap(LatLng? operationPos, List suspects, Color gold) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullScreenMap(
          initialCenter: operationPos ?? const LatLng(-15.7942, -47.8822),
          operationPos: operationPos,
          suspects: suspects,
          gold: gold,
          operationName: _operation!['name'],
        ),
      ),
    );
  }

  void _showMarkerInfo(String info, LatLng pos) {
    setState(() {
      _selectedMarkerPos = pos;
      _selectedMarkerInfo = info;
    });
  }

  Widget _buildMarkerPopup() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4, offset: const Offset(0, 2))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GestureDetector(
                    onTap: () => setState(() {
                      _selectedMarkerPos = null;
                      _selectedMarkerInfo = null;
                    }),
                    child: const Icon(Icons.close, size: 16, color: Colors.grey),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  _selectedMarkerInfo!.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: () => _openInGoogleMaps(_selectedMarkerPos!),
                icon: const Icon(Icons.directions, size: 16),
                label: const Text(
                  'TRAÇAR ROTA (GOOGLE MAPS)',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFBEA55A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(0, 32),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        Icon(Icons.arrow_drop_down, color: Colors.white, size: 20),
        const SizedBox(height: 50),
      ],
    );
  }

  Future<void> _openInGoogleMaps(LatLng pos) async {
    final url = 'https://www.google.com/maps/dir/?api=1&destination=${pos.latitude},${pos.longitude}';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class FullScreenMap extends StatelessWidget {
  final LatLng initialCenter;
  final LatLng? operationPos;
  final List suspects;
  final Color gold;
  final String operationName;

  const FullScreenMap({
    super.key,
    required this.initialCenter,
    this.operationPos,
    required this.suspects,
    required this.gold,
    required this.operationName,
  });

  @override
  Widget build(BuildContext context) {
    final mapController = MapController();
    return Scaffold(
      appBar: AppBar(
        title: Text('MAPA: $operationName'.toUpperCase()),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: 15,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.pcdf.apreensao_inteligente',
              ),
              MarkerLayer(
                markers: [
                  if (operationPos != null)
                    Marker(
                      point: operationPos!,
                      width: 45,
                      height: 45,
                      alignment: Alignment.bottomCenter,
                      child: LeafletMarker(color: gold),
                    ),
                  ...suspects.where((s) => s['latitude'] != null && s['longitude'] != null).map((s) {
                    final sPos = LatLng(
                      double.parse(s['latitude'].toString()),
                      double.parse(s['longitude'].toString()),
                    );
                    return Marker(
                      point: sPos,
                      width: 45,
                      height: 45,
                      alignment: Alignment.bottomCenter,
                      child: const LeafletMarker(color: Colors.red),
                    );
                  }),
                ],
              ),
            ],
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: Column(
              children: [
                _buildFabControl(
                  icon: Icons.add,
                  onPressed: () => mapController.move(mapController.camera.center, mapController.camera.zoom + 1),
                ),
                const SizedBox(height: 8),
                _buildFabControl(
                  icon: Icons.remove,
                  onPressed: () => mapController.move(mapController.camera.center, mapController.camera.zoom - 1),
                ),
                const SizedBox(height: 8),
                _buildFabControl(
                  icon: Icons.my_location,
                  onPressed: () => mapController.move(initialCenter, 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFabControl({required IconData icon, required VoidCallback onPressed}) {
    return FloatingActionButton(
      heroTag: null,
      mini: true,
      backgroundColor: Colors.white,
      onPressed: onPressed,
      child: Icon(icon, color: Colors.black87),
    );
  }
}
