import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_session_service.dart';

class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});
  final String accessToken;
  final String refreshToken;
}

class CepLookupException implements Exception {
  const CepLookupException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class CnpjLookupException implements Exception {
  const CnpjLookupException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class PaginatedList<T> {
  const PaginatedList({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  final int count;
  final String? next;
  final String? previous;
  final List<T> results;

  bool get hasNext => next != null && next!.isNotEmpty;
}

class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.authSessionService,
    this.onUnauthorized,
  });

  final String baseUrl;
  final AuthSessionService authSessionService;
  final void Function()? onUnauthorized;
  String? _accessToken;
  Map<String, dynamic>? _currentUser;

  // Completer para sincronizar tentativas de refresh simultâneas
  Completer<bool>? _refreshCompleter;

  void setAccessToken(String? token) {
    _accessToken = token;
    if (token == null) _currentUser = null;
  }

  Future<Map<String, dynamic>> getCurrentUser() async {
    if (_currentUser != null) return _currentUser!;
    final response = await _sendWithAuth(() => http.get(
          Uri.parse('$baseUrl/api/users/users/me/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao buscar perfil: ${response.body}');
    }
    _currentUser = jsonDecode(response.body) as Map<String, dynamic>;
    return _currentUser!;
  }

  Map<String, String> _jsonHeaders() {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    return headers;
  }

  Map<String, String> _authHeadersOnly() {
    final headers = <String, String>{};
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    return headers;
  }

  Future<bool> _attemptTokenRefresh() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    _refreshCompleter = Completer<bool>();

    final refreshToken = await authSessionService.loadRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      _refreshCompleter!.complete(false);
      _refreshCompleter = null;
      return false;
    }

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/token/refresh/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh': refreshToken}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final newAccess = data['access']?.toString() ?? '';
        final newRefresh = data['refresh']?.toString() ?? refreshToken;

        await authSessionService.saveSession(
          accessToken: newAccess,
          refreshToken: newRefresh,
        );
        _accessToken = newAccess;
        _refreshCompleter!.complete(true);
        _refreshCompleter = null;
        return true;
      }
    } catch (_) {
      // Fallback
    }

    _refreshCompleter!.complete(false);
    _refreshCompleter = null;
    return false;
  }

  Future<http.Response> _sendWithAuth(
      Future<http.Response> Function() fn) async {
    var response = await fn();
    if (response.statusCode == 401) {
      final refreshed = await _attemptTokenRefresh();
      if (refreshed) {
        response = await fn();
      } else {
        onUnauthorized?.call();
      }
    }
    return response;
  }

  Future<AuthTokens> login(
      {required String username, required String password}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/token/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    );
    if (response.statusCode >= 400) {
      throw Exception('Credenciais invalidas');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return AuthTokens(
      accessToken: data['access']?.toString() ?? '',
      refreshToken: data['refresh']?.toString() ?? '',
    );
  }

  Future<dynamic> _getJson(String pathOrUrl) async {
    final uri = pathOrUrl.startsWith('http')
        ? Uri.parse(pathOrUrl)
        : Uri.parse('$baseUrl$pathOrUrl');
    final response = await _sendWithAuth(() => http.get(
          uri,
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao buscar dados: ${response.body}');
    }
    return jsonDecode(response.body);
  }

  Future<List<Map<String, dynamic>>> _getList(String path) async {
    final data = await _getJson(path);
    if (data is List<dynamic>) {
      return data.cast<Map<String, dynamic>>();
    }
    if (data is Map<String, dynamic> && data['results'] is List<dynamic>) {
      final results =
          (data['results'] as List<dynamic>).cast<Map<String, dynamic>>();
      final next = data['next']?.toString();
      if (next != null && next.isNotEmpty) {
        final nextResults = await _getList(next);
        return [...results, ...nextResults];
      }
      return results;
    }
    throw Exception('Formato de lista inesperado.');
  }

  Future<PaginatedList<Map<String, dynamic>>> _getPaginatedList(
      String path) async {
    final data = await _getJson(path);
    if (data is List<dynamic>) {
      return PaginatedList<Map<String, dynamic>>(
        count: data.length,
        results: data.cast<Map<String, dynamic>>(),
      );
    }
    if (data is Map<String, dynamic> && data['results'] is List<dynamic>) {
      final results =
          (data['results'] as List<dynamic>).cast<Map<String, dynamic>>();
      return PaginatedList<Map<String, dynamic>>(
        count: (data['count'] as num?)?.toInt() ?? results.length,
        next: data['next']?.toString(),
        previous: data['previous']?.toString(),
        results: results,
      );
    }
    throw Exception('Formato de lista paginada inesperado.');
  }

  String _buildQuery(Map<String, Object?> params) {
    final filtered = <String, String>{};
    for (final entry in params.entries) {
      final value = entry.value;
      if (value != null && value.toString().isNotEmpty) {
        filtered[entry.key] = value.toString();
      }
    }
    if (filtered.isEmpty) return '';
    return '?${Uri(queryParameters: filtered).query}';
  }

  Future<List<Map<String, dynamic>>> _getAllPages(String path) async {
    final data = await _getJson(path);
    if (data is List<dynamic>) {
      return data.cast<Map<String, dynamic>>();
    }
    if (data is! Map<String, dynamic> || data['results'] is! List<dynamic>) {
      throw Exception('Formato de lista inesperado.');
    }

    final results =
        (data['results'] as List<dynamic>).cast<Map<String, dynamic>>();
    final next = data['next']?.toString();
    if (next == null || next.isEmpty) {
      return results;
    }
    return [...results, ...await _getAllPages(next)];
  }

  Future<void> updateUser({
    required int id,
    required String username,
    required String firstName,
    required String lastName,
    required String email,
    required String role,
    String? registrationNumber,
    bool? isAdmin,
    bool? isActive,
    String? password,
  }) async {
    final body = <String, dynamic>{
      'username': username,
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'role': role,
    };
    if (registrationNumber != null) {
      body['registration_number'] = registrationNumber;
    }
    if (isAdmin != null) {
      body['is_admin'] = isAdmin;
    }
    if (isActive != null) {
      body['is_active'] = isActive;
    }
    if (password != null && password.isNotEmpty) {
      body['password'] = password;
    }

    final response = await _sendWithAuth(() => http.put(
          Uri.parse('$baseUrl/api/users/users/$id/'),
          headers: _jsonHeaders(),
          body: jsonEncode(body),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar usuario: ${response.body}');
    }
  }

  Future<List<Map<String, dynamic>>> listUsers(
      {String? search,
      String? role,
      bool? isAdmin,
      bool? isActive,
      int? excludeOperationPermission}) async {
    final params = <String>[];
    if (search != null && search.isNotEmpty) {
      params.add('search=$search');
    }
    if (role != null && role != 'Todos') {
      params.add('role=${role.toLowerCase()}');
    }
    if (isAdmin != null) params.add('is_admin=$isAdmin');
    if (isActive != null) params.add('is_active=$isActive');
    if (excludeOperationPermission != null) {
      params.add('exclude_operation_permission=$excludeOperationPermission');
    }
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    return _getList('/api/users/users/$query');
  }

  Future<List<Map<String, dynamic>>> listUserMemberships(int userId) async {
    final response = await _sendWithAuth(() => http.get(
          Uri.parse('$baseUrl/api/users/users/$userId/memberships/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao buscar participações: ${response.body}');
    }
    final data = jsonDecode(response.body) as List<dynamic>;
    return data.cast<Map<String, dynamic>>();
  }

  Future<void> createUser({
    required String username,
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String role,
    String? registrationNumber,
    bool isAdmin = false,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/users/users/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'username': username,
            'first_name': firstName,
            'last_name': lastName,
            'email': email,
            'password': password,
            'role': role,
            'registration_number': registrationNumber,
            'is_admin': isAdmin,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao cadastrar usuario: ${response.body}');
    }
  }

  Future<void> deleteTeam(int id) async {
    final response = await _sendWithAuth(() => http.delete(
          Uri.parse('$baseUrl/api/operations/teams/$id/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao remover equipe: ${response.body}');
    }
  }

  Future<void> updateTeam({
    required int id,
    required String name,
    required String description,
  }) async {
    final response = await _sendWithAuth(() => http.patch(
          Uri.parse('$baseUrl/api/operations/teams/$id/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'name': name,
            'description': description,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar equipe: ${response.body}');
    }
  }

  Future<void> deleteSuspect(int id) async {
    final response = await _sendWithAuth(() => http.delete(
          Uri.parse('$baseUrl/api/operations/suspects/$id/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao remover suspeito: ${response.body}');
    }
  }

  Future<void> updateSuspect({
    required int id,
    required String name,
    String? nickname,
    String? cpf,
    String? cep,
    String? state,
    String? city,
    String? neighborhood,
    String? street,
    String? number,
    String? complement,
    double? latitude,
    double? longitude,
    String? type,
    int? teamId,
    String? notes,
  }) async {
    final response = await _sendWithAuth(() => http.patch(
          Uri.parse('$baseUrl/api/operations/suspects/$id/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'name': name,
            'nickname': nickname,
            'cpf': cpf,
            'cep': cep,
            'state': state,
            'city': city,
            'neighborhood': neighborhood,
            'street': street,
            'number': number,
            'complement': complement,
            'latitude': latitude,
            'longitude': longitude,
            'type': type,
            'team': teamId,
            'notes': notes,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar suspeito: ${response.body}');
    }
  }

  Future<void> updateSuspectsTeamBulk({
    required List<int> suspectIds,
    int? teamId,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/suspects/bulk-update-team/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'suspects': suspectIds,
            'team': teamId,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar alvos: ${response.body}');
    }
  }

  Future<void> deleteTeamMember(int id) async {
    final response = await _sendWithAuth(() => http.delete(
          Uri.parse('$baseUrl/api/operations/members/$id/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao remover integrante: ${response.body}');
    }
  }

  Future<List<Map<String, dynamic>>> listOperationMembers({
    int? operationId,
  }) {
    final query = _buildQuery({'operation': operationId});
    return _getList('/api/operations/members/$query');
  }

  Future<PaginatedList<Map<String, dynamic>>> listOperationMembersPage({
    int? operationId,
    int page = 1,
    int pageSize = 20,
  }) {
    final query = _buildQuery({
      'operation': operationId,
      'page': page,
      'page_size': pageSize,
    });
    return _getPaginatedList('/api/operations/members/$query');
  }

  Future<List<Map<String, dynamic>>> listSuspects({int? operationId}) async {
    final query = _buildQuery({'operation': operationId});
    return _getList('/api/operations/suspects/$query');
  }

  Future<PaginatedList<Map<String, dynamic>>> listSuspectsPage({
    int? operationId,
    int page = 1,
    int pageSize = 20,
  }) {
    final query = _buildQuery({
      'operation': operationId,
      'page': page,
      'page_size': pageSize,
    });
    return _getPaginatedList('/api/operations/suspects/$query');
  }

  Future<List<Map<String, dynamic>>> listOperations(
      {String? name, String? city, bool? isClosed}) async {
    final query = _buildQuery({
      'name': name,
      'city': city,
      'is_closed': isClosed,
    });
    return _getList('/api/operations/operations/$query');
  }

  Future<PaginatedList<Map<String, dynamic>>> listOperationsPage({
    String? name,
    String? city,
    bool? isClosed,
    int page = 1,
    int pageSize = 20,
  }) {
    final query = _buildQuery({
      'name': name,
      'city': city,
      'is_closed': isClosed,
      'page': page,
      'page_size': pageSize,
    });
    return _getPaginatedList('/api/operations/operations/$query');
  }

  Future<Map<String, dynamic>> getOperation(int id) async {
    final response = await _sendWithAuth(() => http.get(
          Uri.parse('$baseUrl/api/operations/operations/$id/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao buscar operacao: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> lookupCep(String cep) async {
    final response = await _sendWithAuth(() => http.get(
          Uri.parse('$baseUrl/api/operations/cep/$cep/'),
          headers: _authHeadersOnly(),
        ));

    if (response.statusCode >= 400) {
      String message = 'Falha ao consultar CEP.';
      try {
        final payload = jsonDecode(response.body) as Map<String, dynamic>;
        final detail = payload['detail']?.toString();
        if (detail != null && detail.isNotEmpty) {
          message = detail;
        }
      } catch (_) {
        // Keep fallback message.
      }
      throw CepLookupException(message, statusCode: response.statusCode);
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> lookupCnpj(String cnpj) async {
    final response = await _sendWithAuth(() => http.get(
          Uri.parse('$baseUrl/api/operations/cnpj/$cnpj/'),
          headers: _authHeadersOnly(),
        ));

    if (response.statusCode >= 400) {
      String message = 'Falha ao consultar CNPJ.';
      try {
        final payload = jsonDecode(response.body) as Map<String, dynamic>;
        final detail = payload['detail']?.toString();
        if (detail != null && detail.isNotEmpty) {
          message = detail;
        }
      } catch (_) {
        // Keep fallback message.
      }
      throw CnpjLookupException(message, statusCode: response.statusCode);
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createTeamWithResult({
    required int operationId,
    required String name,
    required String description,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/teams/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'operation': operationId,
            'name': name,
            'description': description,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao criar equipe: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createSuspectWithResult({
    required int operationId,
    int? teamId,
    required String name,
    String? nickname,
    String? cpf,
    String? cep,
    String? state,
    String? city,
    String? neighborhood,
    String? street,
    String? number,
    String? complement,
    double? latitude,
    double? longitude,
    String? notes,
    String? type,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/suspects/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'operation': operationId,
            'team': teamId,
            'name': name,
            'nickname': nickname,
            'cpf': cpf,
            'cep': cep,
            'state': state,
            'city': city,
            'neighborhood': neighborhood,
            'street': street,
            'number': number,
            'complement': complement,
            'latitude': latitude,
            'longitude': longitude,
            'notes': notes,
            'type': type,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao cadastrar suspeito: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> createOperation({
    required String name,
    required String date,
    String? description,
    String? cep,
    String? state,
    String? city,
    String? neighborhood,
    String? street,
    String? number,
    String? complement,
    String? address,
    double? latitude,
    double? longitude,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/operations/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'name': name,
            'date': date,
            'description': description,
            'cep': cep,
            'state': state,
            'city': city,
            'neighborhood': neighborhood,
            'street': street,
            'number': number,
            'complement': complement,
            'address': address,
            'latitude': latitude,
            'longitude': longitude,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao cadastrar operacao: ${response.body}');
    }
  }

  Future<void> updateOperation({
    required int id,
    required String name,
    required String date,
    String? description,
    String? cep,
    String? state,
    String? city,
    String? neighborhood,
    String? street,
    String? number,
    String? complement,
    String? address,
    double? latitude,
    double? longitude,
    bool? isClosed,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      'date': date,
    };
    if (description != null) body['description'] = description;
    if (cep != null) body['cep'] = cep;
    if (state != null) body['state'] = state;
    if (city != null) body['city'] = city;
    if (neighborhood != null) body['neighborhood'] = neighborhood;
    if (street != null) body['street'] = street;
    if (number != null) body['number'] = number;
    if (complement != null) body['complement'] = complement;
    if (address != null) body['address'] = address;
    if (latitude != null) body['latitude'] = latitude;
    if (longitude != null) body['longitude'] = longitude;
    if (isClosed != null) body['is_closed'] = isClosed;

    final response = await _sendWithAuth(() => http.put(
          Uri.parse('$baseUrl/api/operations/operations/$id/'),
          headers: _jsonHeaders(),
          body: jsonEncode(body),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar operacao: ${response.body}');
    }
  }

  Future<void> closeOperation(int id) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/operations/$id/close/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao encerrar operacao: ${response.body}');
    }
  }

  Future<void> reopenOperation(int id) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/operations/$id/reopen/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao reabrir operacao: ${response.body}');
    }
  }

  Future<void> createTeamMember({
    required int operationId,
    required int userId,
    required String role,
    required bool isPrimary,
    int? teamId,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/members/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'operation': operationId,
            'user': userId,
            'role': role,
            'is_primary': isPrimary,
            if (teamId != null) 'team': teamId,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao cadastrar equipe: ${response.body}');
    }
  }

  Future<void> createTeamMembersBulk({
    required int operationId,
    required int teamId,
    required List<int> userIds,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/members/bulk-create/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'operation': operationId,
            'team': teamId,
            'users': userIds,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao cadastrar membros em lote: ${response.body}');
    }
  }

  Future<void> deleteTeamMembersBulk(List<int> ids) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/members/bulk-delete/'),
          headers: _jsonHeaders(),
          body: jsonEncode({'ids': ids}),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao remover membros em lote: ${response.body}');
    }
  }

  Future<void> updateTeamMember({
    required int id,
    dynamic teamId = -1, // -1 means no change, null means remove from team
    String? role,
    bool? isPrimary,
  }) async {
    final body = <String, dynamic>{};
    if (teamId != -1) body['team'] = teamId;
    if (role != null) body['role'] = role;
    if (isPrimary != null) body['is_primary'] = isPrimary;

    final response = await _sendWithAuth(() => http.patch(
          Uri.parse('$baseUrl/api/operations/members/$id/'),
          headers: _jsonHeaders(),
          body: jsonEncode(body),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar integrante: ${response.body}');
    }
  }

  Future<List<Map<String, dynamic>>> listCategories(
      {String? name, bool? isActive}) async {
    final params = <String>[];
    if (name != null && name.isNotEmpty) params.add('search=$name');
    if (isActive != null) params.add('is_active=$isActive');
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    return _getList('/api/catalog/categories/$query');
  }

  Future<void> createCategory({
    required String name,
    required String description,
    bool isActive = true,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/catalog/categories/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'name': name,
            'description': description,
            'is_active': isActive,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao cadastrar categoria: ${response.body}');
    }
  }

  Future<void> createChecklist({
    required int? categoryId,
    required String name,
    required String description,
    required Map<String, dynamic> estruturaJson,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/catalog/forms/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'category': categoryId,
            'name': name,
            'description': description,
            'estrutura_json': estruturaJson,
            'is_active': true,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao cadastrar checklist: ${response.body}');
    }
  }

  Future<void> updateCategory({
    required int id,
    required String name,
    required String description,
    bool? isActive,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      'description': description,
    };
    if (isActive != null) body['is_active'] = isActive;

    final response = await _sendWithAuth(() => http.patch(
          Uri.parse('$baseUrl/api/catalog/categories/$id/'),
          headers: _jsonHeaders(),
          body: jsonEncode(body),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar categoria: ${response.body}');
    }
  }

  Future<void> deleteCategory(int id) async {
    final response = await _sendWithAuth(() => http.delete(
          Uri.parse('$baseUrl/api/catalog/categories/$id/'),
          headers: _jsonHeaders(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao excluir categoria: ${response.body}');
    }
  }

  Future<void> updateChecklist({
    required int id,
    required int? categoryId,
    required String name,
    required String description,
    required Map<String, dynamic> estruturaJson,
    bool? isActive,
  }) async {
    final body = <String, dynamic>{
      'category': categoryId,
      'name': name,
      'description': description,
      'estrutura_json': estruturaJson,
    };
    if (isActive != null) body['is_active'] = isActive;

    final response = await _sendWithAuth(() => http.patch(
          Uri.parse('$baseUrl/api/catalog/forms/$id/'),
          headers: _jsonHeaders(),
          body: jsonEncode(body),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar checklist: ${response.body}');
    }
  }

  Future<void> duplicateChecklist(int id) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/catalog/forms/$id/duplicate/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao duplicar checklist: ${response.body}');
    }
  }

  Future<void> deleteChecklist(int id) async {
    final response = await _sendWithAuth(() => http.delete(
          Uri.parse('$baseUrl/api/catalog/forms/$id/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao excluir checklist: ${response.body}');
    }
  }

  // Custody / Seizure Records
  Future<List<Map<String, dynamic>>> listSeizureRecords(
      {int? operationId,
      int? suspectId,
      String? status,
      String? search}) async {
    final query = _buildQuery({
      'operation': operationId,
      'suspect': suspectId,
      'status': status,
      'search': search,
    });
    return _getAllPages('/api/custody/records/$query');
  }

  Future<PaginatedList<Map<String, dynamic>>> listSeizureRecordsPage({
    int? operationId,
    int? suspectId,
    String? status,
    String? search,
    int page = 1,
    int pageSize = 20,
  }) {
    final query = _buildQuery({
      'operation': operationId,
      'suspect': suspectId,
      'status': status,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    return _getPaginatedList('/api/custody/records/$query');
  }

  Future<Map<String, dynamic>> getSeizureRecord(int id) async {
    final response = await _sendWithAuth(() => http.get(
          Uri.parse('$baseUrl/api/custody/records/$id/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao buscar auto de apreensão: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createSeizureRecord({
    required int operationId,
    int? suspectId,
    Map<String, dynamic>? extraData,
  }) async {
    final body = <String, dynamic>{
      'operation': operationId,
      'suspect': suspectId,
    };
    if (extraData != null) {
      body.addAll(extraData);
    }
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/custody/records/'),
          headers: _jsonHeaders(),
          body: jsonEncode(body),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao criar auto de apreensão: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> updateSeizureRecord({
    required int id,
    int? suspectId,
    bool clearSuspect = false,
    Map<String, dynamic>? extraData,
  }) async {
    final body = <String, dynamic>{};
    if (clearSuspect) {
      body['suspect'] = null;
    } else if (suspectId != null) {
      body['suspect'] = suspectId;
    }
    if (extraData != null) {
      body.addAll(extraData);
    }

    final response = await _sendWithAuth(() => http.patch(
          Uri.parse('$baseUrl/api/custody/records/$id/'),
          headers: _jsonHeaders(),
          body: jsonEncode(body),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar auto: ${response.body}');
    }
  }

  Future<List<Map<String, dynamic>>> listSeizureItems(
      {int? categoryId, String? identifier}) async {
    final query = _buildQuery({
      'category': categoryId,
      'identifier': identifier,
    });
    return _getAllPages('/api/custody/items/$query');
  }

  Future<PaginatedList<Map<String, dynamic>>> listSeizureItemsPage({
    int? categoryId,
    String? identifier,
    int page = 1,
    int pageSize = 20,
  }) {
    final query = _buildQuery({
      'category': categoryId,
      'identifier': identifier,
      'page': page,
      'page_size': pageSize,
    });
    return _getPaginatedList('/api/custody/items/$query');
  }

  Future<Map<String, dynamic>> createSeizureItem({
    required int seizureRecordId,
    required int formTemplateId,
    String? identifier,
    Map<String, dynamic>? respostasJson,
    List<String>? imagePaths,
  }) async {
    final uri = Uri.parse('$baseUrl/api/custody/items/');
    final request = http.MultipartRequest('POST', uri);

    if (_accessToken != null) {
      request.headers['Authorization'] = 'Bearer $_accessToken';
    }

    request.fields['seizure_record'] = seizureRecordId.toString();
    request.fields['form_template'] = formTemplateId.toString();
    if (identifier != null) request.fields['identifier'] = identifier;
    request.fields['respostas_json'] = jsonEncode(respostasJson);

    if (imagePaths != null) {
      for (final path in imagePaths) {
        request.files.add(await http.MultipartFile.fromPath('images', path));
      }
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode >= 400) {
      throw Exception('Erro ao criar item do auto: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateSeizureItem({
    required int itemId,
    String? identifier,
    Map<String, dynamic>? respostasJson,
    List<String>? newImagePaths,
    List<int>? removeAttachmentIds,
  }) async {
    final uri = Uri.parse('$baseUrl/api/custody/items/$itemId/');
    final request = http.MultipartRequest('PATCH', uri);

    if (_accessToken != null) {
      request.headers['Authorization'] = 'Bearer $_accessToken';
    }

    if (identifier != null) {
      request.fields['identifier'] = identifier;
    }
    if (respostasJson != null) {
      request.fields['respostas_json'] = jsonEncode(respostasJson);
    }

    if (removeAttachmentIds != null && removeAttachmentIds.isNotEmpty) {
      request.fields['remove_attachments'] = removeAttachmentIds.join(',');
    }

    if (newImagePaths != null) {
      for (final path in newImagePaths) {
        request.files.add(await http.MultipartFile.fromPath('images', path));
      }
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode >= 400) {
      throw Exception('Erro ao atualizar item do auto: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> rescueSeizureItem({
    required int originalItemId,
    required int targetRecordId,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/custody/items/$originalItemId/rescue/'),
          headers: _jsonHeaders(),
          body: jsonEncode({'seizure_record': targetRecordId}),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao resgatar item: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> deleteSeizureRecord(int id) async {
    final response = await _sendWithAuth(() => http.delete(
          Uri.parse('$baseUrl/api/custody/records/$id/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao remover auto de apreensão: ${response.body}');
    }
  }

  Future<void> deleteSeizureItem(int itemId) async {
    final response = await _sendWithAuth(() => http.delete(
          Uri.parse('$baseUrl/api/custody/items/$itemId/'),
          headers: _jsonHeaders(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao excluir item do auto: ${response.body}');
    }
  }

  Future<Map<String, dynamic>> closeSeizureRecord(int id) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/custody/records/$id/approve/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao aprovar auto de apreensão: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> submitSeizureRecord(int id) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/custody/records/$id/submit/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao enviar auto para revisao: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> rejectSeizureRecord(int id) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/custody/records/$id/reject/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao reprovar auto de apreensao: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> fillSeizureRecordFromLastRecord(int id) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/custody/records/$id/fill_from_last_record/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao recuperar dados do último auto: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> generateSeizurePdf(int id) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/documents/seizures/$id/generate-pdf/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao gerar PDF: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> listOperationApprovalPermissions(
      {required int operationId}) {
    return _getList(
        '/api/operations/approval-permissions/?operation=$operationId');
  }

  Future<void> grantOperationApprovalPermission({
    required int operationId,
    required int userId,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/api/operations/approval-permissions/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'operation': operationId,
            'user': userId,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception(
          'Erro ao conceder permissão de aprovação: ${response.body}');
    }
  }

  Future<void> grantOperationApprovalPermissionsBulk({
    required int operationId,
    required List<int> userIds,
  }) async {
    final response = await _sendWithAuth(() => http.post(
          Uri.parse(
              '$baseUrl/api/operations/approval-permissions/bulk-create/'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'operation': operationId,
            'users': userIds,
          }),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao conceder permissões em lote: ${response.body}');
    }
  }

  Future<void> revokeOperationApprovalPermission(int permissionId) async {
    final response = await _sendWithAuth(() => http.delete(
          Uri.parse(
              '$baseUrl/api/operations/approval-permissions/$permissionId/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception(
          'Erro ao revogar permissão de aprovação: ${response.body}');
    }
  }

  Future<Map<String, dynamic>> getSystemStats() async {
    final response = await _sendWithAuth(() => http.get(
          Uri.parse('$baseUrl/api/health/stats/'),
          headers: _authHeadersOnly(),
        ));
    if (response.statusCode >= 400) {
      throw Exception('Erro ao buscar estatísticas: ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> listChecklists(
      {String? name, bool? isActive, int? categoryId}) async {
    final params = <String>[];
    if (name != null && name.isNotEmpty) params.add('name=$name');
    if (isActive != null) params.add('is_active=$isActive');
    if (categoryId != null) params.add('category=$categoryId');
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    return _getList('/api/catalog/forms/$query');
  }

  Future<Map<String, dynamic>> analyzeSeizureItem({
    required Map<String, dynamic> structure,
    required List<String> imagePaths,
    List<int>? attachmentIds,
  }) async {
    // Helper local para lidar com multipart request + auth
    Future<http.Response> sendMultipart() async {
      final uri = Uri.parse('$baseUrl/api/custody/items/analyze/');
      final request = http.MultipartRequest('POST', uri);

      if (_accessToken != null) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }

      request.fields['structure'] = jsonEncode(structure);

      if (attachmentIds != null && attachmentIds.isNotEmpty) {
        request.fields['attachment_ids'] = attachmentIds.join(',');
      }

      for (final path in imagePaths) {
        request.files.add(await http.MultipartFile.fromPath('images', path));
      }

      final streamedResponse = await request.send();
      return http.Response.fromStream(streamedResponse);
    }

    var response = await sendMultipart();

    // Se falhar por 401, tenta refresh e repete
    if (response.statusCode == 401) {
      final refreshed = await _attemptTokenRefresh();
      if (refreshed) {
        response = await sendMultipart();
      } else {
        onUnauthorized?.call();
      }
    }

    if (response.statusCode >= 400) {
      throw Exception('Erro na analise da IA: ${response.body}');
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}
