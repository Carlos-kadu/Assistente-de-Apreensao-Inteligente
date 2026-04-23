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
          SnackBar(content: Text('Erro ao carregar detalhes: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_operation == null) return const Scaffold(body: Center(child: Text('Operação não encontrada')));

    const pcdfGold = Color(0xFFBEA55A);
    final lat = double.tryParse(_operation!['latitude']?.toString() ?? '');
    final lon = double.tryParse(_operation!['longitude']?.toString() ?? '');
    final operationPos = (lat != null && lon != null) ? LatLng(lat, lon) : null;
    final suspects = (_operation!['operation_suspects'] as List? ?? []);

    return Scaffold(
      appBar: AppBar(
        title: Text(_operation!['name']),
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
            _buildMap(operationPos, suspects, pcdfGold),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Descrição', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(_operation!['description'] ?? 'Sem descrição'),
                  const Divider(height: 40),

                  _buildMenuCard(
                    title: 'Gestão de Equipes',
                    subtitle: '${(_operation!['teams'] as List? ?? []).length} equipes cadastradas',
                    icon: Icons.groups,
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
                  const SizedBox(height: 12),
                  _buildMenuCard(
                    title: 'Gestão de Suspeitos',
                    subtitle: '${suspects.length} suspeitos identificados',
                    icon: Icons.person_search,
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFBEA55A).withOpacity(0.1),
          child: Icon(icon, color: const Color(0xFFBEA55A)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
      ),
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
        content: Text(info),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
