import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_client.dart';

class SuspectDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> suspect;
  final ApiClient apiClient;

  const SuspectDetailsScreen({
    super.key,
    required this.suspect,
    required this.apiClient,
  });

  @override
  State<SuspectDetailsScreen> createState() => _SuspectDetailsScreenState();
}

class _SuspectDetailsScreenState extends State<SuspectDetailsScreen> {
  late Map<String, dynamic> _suspect;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _suspect = widget.suspect;
  }

  Future<void> _refreshSuspect() async {
    setState(() => _loading = true);
    try {
      // Assuming there's a getSuspect or similar, if not we refresh via operation
      final op = await widget.apiClient.getOperation(_suspect['operation']);
      final updated = (op['operation_suspects'] as List).firstWhere(
        (s) => s['id'] == _suspect['id'],
        orElse: () => _suspect,
      );
      setState(() {
        _suspect = updated;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    final lat = double.tryParse(_suspect['latitude']?.toString() ?? '');
    final lon = double.tryParse(_suspect['longitude']?.toString() ?? '');
    final pos = (lat != null && lon != null) ? LatLng(lat, lon) : null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_suspect['name'].toString().toUpperCase()),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshSuspect,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMap(pos, pcdfGold),
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildInfoSection('DADOS DO ALVO', [
                          _buildInfoRow('TIPO', _suspect['type'] == 'COMPANY' ? 'PESSOA JURÍDICA' : 'PESSOA FÍSICA'),
                          _buildInfoRow(_suspect['type'] == 'COMPANY' ? 'FANTASIA' : 'APELIDO', _suspect['nickname'] ?? 'N/A'),
                          _buildInfoRow(_suspect['type'] == 'COMPANY' ? 'CNPJ' : 'CPF', _suspect['cpf'] ?? 'N/A'),
                        ]),
                        const SizedBox(height: 32),
                        _buildInfoSection('VÍNCULO OPERACIONAL', [
                          _buildInfoRow('EQUIPE', _suspect['team_name'] ?? 'NÃO ATRIBUÍDO'),
                        ]),
                        const SizedBox(height: 32),
                        _buildInfoSection('OBSERVAÇÕES', [
                          Text(
                            _suspect['notes']?.toString().toUpperCase() ?? 'SEM OBSERVAÇÕES.',
                            style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.5),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildMap(LatLng? pos, Color gold) {
    return SizedBox(
      height: 300,
      width: double.infinity,
      child: pos == null
          ? Container(
              color: Colors.grey[100],
              child: const Center(
                child: Text(
                  'LOCALIZAÇÃO NÃO CADASTRADA',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
                ),
              ),
            )
          : FlutterMap(
              options: MapOptions(
                initialCenter: pos,
                initialZoom: 15,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.pcdf.apreensao_inteligente',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: pos,
                      width: 50,
                      height: 50,
                      child: const Icon(Icons.location_on, color: Colors.red, size: 45),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildInfoSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.grey,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label.toUpperCase(),
              style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(
              value.toUpperCase(),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
