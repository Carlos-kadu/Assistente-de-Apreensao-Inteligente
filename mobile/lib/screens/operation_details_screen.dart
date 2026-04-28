import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_client.dart';
import 'operation_teams_screen.dart';
import 'operation_suspects_screen.dart';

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

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    setState(() => _loading = true);
    try {
      final data = await widget.apiClient.getOperation(widget.operationId);
      setState(() {
        _operation = data;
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
                ],
              ),
            ),
          ],
        ),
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
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: operationPos ?? const LatLng(-15.7942, -47.8822),
          initialZoom: 13,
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
                  width: 50,
                  height: 50,
                  child: GestureDetector(
                    onTap: () => _showMarkerInfo('Operação: ${_operation!['name']}'),
                    child: Icon(Icons.location_on, color: gold, size: 45),
                  ),
                ),
              ...suspects.where((s) => s['latitude'] != null && s['longitude'] != null).map((s) {
                final sPos = LatLng(
                  double.parse(s['latitude'].toString()),
                  double.parse(s['longitude'].toString()),
                );
                return Marker(
                  point: sPos,
                  width: 40,
                  height: 40,
                  child: GestureDetector(
                    onTap: () => _showMarkerInfo('Suspeito: ${s['name']}\nApelido: ${s['nickname'] ?? 'N/A'}'),
                    child: const Icon(Icons.person_pin_circle, color: Colors.red, size: 35),
                  ),
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  void _showMarkerInfo(String info) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(info.toUpperCase()),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
