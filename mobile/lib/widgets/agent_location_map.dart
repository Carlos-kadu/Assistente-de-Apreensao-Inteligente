import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../services/agent_location_service.dart';

class AppAgentLocationMarker extends StatelessWidget {
  const AppAgentLocationMarker({
    super.key,
    required this.isLastKnown,
  });

  static const double width = 42;
  static const double height = 42;

  final bool isLastKnown;

  @override
  Widget build(BuildContext context) {
    final color = isLastKnown ? Colors.deepOrange : const Color(0xFF0F9D58);

    return Tooltip(
      message: isLastKnown
          ? 'Ultima localizacao conhecida'
          : 'Minha localizacao atual',
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border:
                    Border.all(color: color.withValues(alpha: 0.35), width: 2),
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

mixin AgentLocationMapMixin<T extends StatefulWidget> on State<T> {
  final AgentLocationService _agentLocationService =
      const AgentLocationService();

  LatLng? _agentLocation;
  bool _agentLocationIsLastKnown = false;
  bool _agentLocationLoading = false;
  bool _agentLocationConsentAsked = false;
  String? _agentLocationWarning;

  LatLng? get agentLocation => _agentLocation;
  bool get agentLocationIsLastKnown => _agentLocationIsLastKnown;
  bool get agentLocationLoading => _agentLocationLoading;
  String? get agentLocationWarning => _agentLocationWarning;

  String get agentLocationInfo {
    return _agentLocationIsLastKnown
        ? 'Ultima localizacao conhecida do agente'
        : 'Minha localizacao atual';
  }

  Future<void> promptForAgentLocationOnFirstMapOpen({
    required MapController mapController,
    required double zoom,
    bool moveMap = false,
  }) async {
    if (_agentLocationConsentAsked) return;
    _agentLocationConsentAsked = true;

    final permission = await _agentLocationService.checkPermission();
    if (!mounted) return;

    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      await refreshAgentLocation(
          mapController: mapController, zoom: zoom, moveMap: moveMap);
      return;
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _agentLocationWarning =
            'Permissao de localizacao bloqueada nas configuracoes do sistema.';
      });
      return;
    }

    final allowed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Usar minha localizacao?'),
        content: const Text(
          'O mapa pode exibir sua posicao atual APENAS neste dispositivo para apoiar a atuacao em campo. ',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('AGORA NAO'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('PERMITIR'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (allowed == true) {
      await refreshAgentLocation(
          mapController: mapController, zoom: zoom, moveMap: moveMap);
    } else {
      setState(() {
        _agentLocationWarning =
            'Localizacao do agente desativada por falta de consentimento.';
      });
    }
  }

  Future<void> refreshAgentLocation({
    required MapController mapController,
    required double zoom,
    bool moveMap = true,
  }) async {
    setState(() {
      _agentLocationLoading = true;
      _agentLocationWarning = null;
    });

    try {
      final result = await _agentLocationService.getLocation();
      if (!mounted) return;

      setState(() {
        _agentLocation = result.point;
        _agentLocationIsLastKnown = result.isLastKnown;
        _agentLocationLoading = false;
        _agentLocationWarning = result.isLastKnown
            ? 'Exibindo ultima localizacao conhecida. Atualize quando o GPS estiver disponivel.'
            : null;
      });

      if (moveMap) {
        mapController.move(result.point, zoom);
      }
    } on AgentLocationFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _agentLocationLoading = false;
        _agentLocationWarning = failure.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _agentLocationLoading = false;
        _agentLocationWarning =
            'Nao foi possivel atualizar a localizacao do agente.';
      });
    }
  }

  Marker? buildAgentLocationMarker({required VoidCallback onTap}) {
    final point = _agentLocation;
    if (point == null) return null;

    return Marker(
      point: point,
      width: AppAgentLocationMarker.width,
      height: AppAgentLocationMarker.height,
      alignment: Alignment.center,
      rotate: false,
      child: GestureDetector(
        onTap: onTap,
        child: AppAgentLocationMarker(isLastKnown: _agentLocationIsLastKnown),
      ),
    );
  }

  List<Marker> buildAgentLocationMarkers({required VoidCallback onTap}) {
    final marker = buildAgentLocationMarker(onTap: onTap);
    return marker == null ? const [] : [marker];
  }

  Widget buildAgentLocationWarningBanner() {
    final warning = _agentLocationWarning;
    if (warning == null) return const SizedBox.shrink();

    return Positioned(
      left: 8,
      right: 52,
      top: 8,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(4),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4)
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, size: 18, color: Color(0xFFBEA55A)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                warning,
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildAgentLocationControl({
    required MapController mapController,
    required double zoom,
  }) {
    return _AgentLocationControl(
      loading: _agentLocationLoading,
      onPressed: () =>
          refreshAgentLocation(mapController: mapController, zoom: zoom),
    );
  }
}

class _AgentLocationControl extends StatelessWidget {
  const _AgentLocationControl({
    required this.loading,
    required this.onPressed,
  });

  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4),
        ],
      ),
      child: IconButton(
        tooltip: 'Atualizar minha localizacao',
        icon: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Color(0xFFBEA55A)),
              )
            : const Icon(Icons.gps_fixed, color: Colors.black87, size: 20),
        onPressed: loading ? null : onPressed,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
