import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum AgentLocationFailureReason {
  permissionDenied,
  permissionDeniedForever,
  serviceDisabled,
  unavailable,
}

class AgentLocationFailure implements Exception {
  const AgentLocationFailure(this.reason, this.message);

  final AgentLocationFailureReason reason;
  final String message;
}

class AgentLocationResult {
  const AgentLocationResult({
    required this.point,
    required this.isLastKnown,
    this.timestamp,
  });

  final LatLng point;
  final bool isLastKnown;
  final DateTime? timestamp;
}

class AgentLocationService {
  const AgentLocationService();

  Future<LocationPermission> checkPermission() {
    return Geolocator.checkPermission();
  }

  Future<AgentLocationResult> getLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const AgentLocationFailure(
        AgentLocationFailureReason.serviceDisabled,
        'GPS indisponivel. Ative os servicos de localizacao do dispositivo.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const AgentLocationFailure(
        AgentLocationFailureReason.permissionDenied,
        'Permissao de localizacao negada. O marcador do agente foi desativado.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const AgentLocationFailure(
        AgentLocationFailureReason.permissionDeniedForever,
        'Permissao de localizacao bloqueada. Habilite nas configuracoes do sistema.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return _fromPosition(position, isLastKnown: false);
    } catch (_) {
      final lastKnownPosition = await Geolocator.getLastKnownPosition();
      if (lastKnownPosition != null) {
        return _fromPosition(lastKnownPosition, isLastKnown: true);
      }

      throw const AgentLocationFailure(
        AgentLocationFailureReason.unavailable,
        'Nao foi possivel obter a localizacao atual nem a ultima conhecida.',
      );
    }
  }

  AgentLocationResult _fromPosition(
    Position position, {
    required bool isLastKnown,
  }) {
    return AgentLocationResult(
      point: LatLng(position.latitude, position.longitude),
      isLastKnown: isLastKnown,
      timestamp: position.timestamp,
    );
  }
}
