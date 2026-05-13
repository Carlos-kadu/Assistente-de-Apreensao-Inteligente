import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_client.dart';
import '../widgets/agent_location_map.dart';
import '../widgets/app_map_marker.dart';
import 'seizure_record_editor_screen.dart';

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

class _SuspectDetailsScreenState extends State<SuspectDetailsScreen>
    with AgentLocationMapMixin<SuspectDetailsScreen> {
  late Map<String, dynamic> _suspect;
  bool _loading = false;
  final MapController _mapController = MapController();
  LatLng? _selectedMarkerPos;
  String? _selectedMarkerInfo;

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
    if (pos != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        promptForAgentLocationOnFirstMapOpen(
          mapController: _mapController,
          zoom: 15,
        );
      });
    }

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
              padding: const EdgeInsets.only(bottom: 104),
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
                          _buildInfoRow(
                              'TIPO',
                              _suspect['type'] == 'COMPANY'
                                  ? 'PESSOA JURÍDICA'
                                  : 'PESSOA FÍSICA'),
                          _buildInfoRow(
                              _suspect['type'] == 'COMPANY'
                                  ? 'FANTASIA'
                                  : 'APELIDO',
                              _suspect['nickname'] ?? 'N/A'),
                          _buildInfoRow(
                              _suspect['type'] == 'COMPANY' ? 'CNPJ' : 'CPF',
                              _suspect['cpf'] ?? 'N/A'),
                        ]),
                        const SizedBox(height: 32),
                        _buildInfoSection('VÍNCULO OPERACIONAL', [
                          _buildInfoRow('EQUIPE',
                              _suspect['team_name'] ?? 'NÃO ATRIBUÍDO'),
                        ]),
                        const SizedBox(height: 32),
                        _buildInfoSection('ENDEREÇO', [
                          _buildInfoRow('CEP', _suspect['cep'] ?? 'N/A'),
                          _buildInfoRow('UF', _suspect['state'] ?? 'N/A'),
                          _buildInfoRow('CIDADE', _suspect['city'] ?? 'N/A'),
                          _buildInfoRow(
                              'BAIRRO', _suspect['neighborhood'] ?? 'N/A'),
                          _buildInfoRow(
                              'LOGRADOURO', _suspect['street'] ?? 'N/A'),
                          _buildInfoRow('NÚMERO', _suspect['number'] ?? 'N/A'),
                          _buildInfoRow(
                              'COMPLEMENTO', _suspect['complement'] ?? 'N/A'),
                        ]),
                        const SizedBox(height: 32),
                        _buildInfoSection('OBSERVAÇÕES', [
                          Text(
                            _suspect['notes']?.toString().toUpperCase() ??
                                'SEM OBSERVAÇÕES.',
                            style: const TextStyle(
                                fontSize: 13,
                                color: Colors.black87,
                                height: 1.5),
                          ),
                        ]),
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
                operationId: _suspect['operation'] as int,
                initialSuspectId: _suspect['id'] as int,
              ),
            ),
          );
          if (mounted) {
            await _refreshSuspect();
          }
        },
        label: const Text('NOVO AUTO',
            style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        icon: const Icon(Icons.assignment_add),
        backgroundColor: pcdfGold,
        elevation: 4,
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
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.grey),
                ),
              ),
            )
          : Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: pos,
                    initialZoom: 15,
                    onTap: (_, __) => setState(() {
                      _selectedMarkerPos = null;
                      _selectedMarkerInfo = null;
                    }),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.pcdf.apreensao_inteligente',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: pos,
                          width: AppMapMarker.width,
                          height: AppMapMarker.height,
                          alignment: Alignment.center,
                          rotate: false,
                          child: GestureDetector(
                            onTap: () => _showMarkerInfo(
                                'Suspeito: ${_suspect['name']}', pos),
                            child: const AppMapMarker(color: Colors.red),
                          ),
                        ),
                        ...buildAgentLocationMarkers(
                          onTap: () => _showMarkerInfo(
                              agentLocationInfo, agentLocation!),
                        ),
                        if (_selectedMarkerPos != null &&
                            _selectedMarkerInfo != null)
                          Marker(
                            point: _selectedMarkerPos!,
                            width: 230,
                            height: 200,
                            alignment: Alignment.bottomCenter,
                            rotate: false,
                            child: Transform.translate(
                              offset: const Offset(0, -10),
                              child: _buildMarkerPopup(),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                buildAgentLocationWarningBanner(),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Column(
                    children: [
                      _buildMapControl(
                        icon: Icons.add,
                        onPressed: () => _mapController.move(
                            _mapController.camera.center,
                            _mapController.camera.zoom + 1),
                      ),
                      const SizedBox(height: 4),
                      _buildMapControl(
                        icon: Icons.remove,
                        onPressed: () => _mapController.move(
                            _mapController.camera.center,
                            _mapController.camera.zoom - 1),
                      ),
                      const SizedBox(height: 8),
                      _buildMapControl(
                        icon: Icons.fullscreen,
                        onPressed: () => _openFullScreenMap(pos, gold),
                      ),
                      const SizedBox(height: 4),
                      buildAgentLocationControl(
                          mapController: _mapController, zoom: 15),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildMapControl(
      {required IconData icon, required VoidCallback onPressed}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4),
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

  void _openFullScreenMap(LatLng pos, Color gold) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullScreenSuspectMap(
          initialCenter: pos,
          suspectName: _suspect['name'],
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
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: const Offset(0, 2))
            ],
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
                    child:
                        const Icon(Icons.close, size: 16, color: Colors.grey),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  _selectedMarkerInfo!.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.bold),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(0, 32),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        const Icon(Icons.arrow_drop_down, color: Colors.white, size: 20),
      ],
    );
  }

  Future<void> _openInGoogleMaps(LatLng pos) async {
    final url =
        'https://www.google.com/maps/dir/?api=1&destination=${pos.latitude},${pos.longitude}';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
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
              style: const TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                  fontWeight: FontWeight.bold),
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

class FullScreenSuspectMap extends StatefulWidget {
  final LatLng initialCenter;
  final String suspectName;

  const FullScreenSuspectMap({
    super.key,
    required this.initialCenter,
    required this.suspectName,
  });

  @override
  State<FullScreenSuspectMap> createState() => _FullScreenSuspectMapState();
}

class _FullScreenSuspectMapState extends State<FullScreenSuspectMap>
    with AgentLocationMapMixin<FullScreenSuspectMap> {
  final MapController _mapController = MapController();
  LatLng? _selectedMarkerPos;
  String? _selectedMarkerInfo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      promptForAgentLocationOnFirstMapOpen(
        mapController: _mapController,
        zoom: 15,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('MAPA: ${widget.suspectName}'.toUpperCase()),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.initialCenter,
              initialZoom: 15,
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
                  Marker(
                    point: widget.initialCenter,
                    width: AppMapMarker.width,
                    height: AppMapMarker.height,
                    alignment: Alignment.center,
                    rotate: false,
                    child: GestureDetector(
                      onTap: () => _showMarkerInfo(
                          'Suspeito: ${widget.suspectName}',
                          widget.initialCenter),
                      child: const AppMapMarker(color: Colors.red),
                    ),
                  ),
                  ...buildAgentLocationMarkers(
                    onTap: () =>
                        _showMarkerInfo(agentLocationInfo, agentLocation!),
                  ),
                  if (_selectedMarkerPos != null && _selectedMarkerInfo != null)
                    Marker(
                      point: _selectedMarkerPos!,
                      width: 230,
                      height: 200,
                      alignment: Alignment.bottomCenter,
                      rotate: false,
                      child: Transform.translate(
                        offset: const Offset(0, -10),
                        child: _buildMarkerPopup(),
                      ),
                    ),
                ],
              ),
            ],
          ),
          buildAgentLocationWarningBanner(),
          Positioned(
            right: 16,
            bottom: 16,
            child: Column(
              children: [
                _buildFabControl(
                  icon: Icons.add,
                  onPressed: () => _mapController.move(
                      _mapController.camera.center,
                      _mapController.camera.zoom + 1),
                ),
                const SizedBox(height: 8),
                _buildFabControl(
                  icon: Icons.remove,
                  onPressed: () => _mapController.move(
                      _mapController.camera.center,
                      _mapController.camera.zoom - 1),
                ),
                const SizedBox(height: 8),
                buildAgentLocationControl(
                    mapController: _mapController, zoom: 15),
              ],
            ),
          ),
        ],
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
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: const Offset(0, 2))
            ],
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
                    child:
                        const Icon(Icons.close, size: 16, color: Colors.grey),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  _selectedMarkerInfo!.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.bold),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(0, 32),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        const Icon(Icons.arrow_drop_down, color: Colors.white, size: 20),
      ],
    );
  }

  Future<void> _openInGoogleMaps(LatLng pos) async {
    final url =
        'https://www.google.com/maps/dir/?api=1&destination=${pos.latitude},${pos.longitude}';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildFabControl(
      {required IconData icon, required VoidCallback onPressed}) {
    return FloatingActionButton(
      heroTag: null,
      mini: true,
      backgroundColor: Colors.white,
      onPressed: onPressed,
      child: Icon(icon, color: Colors.black87),
    );
  }
}
