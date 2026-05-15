import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'operation_details_screen.dart';

class UserDetailsScreen extends StatefulWidget {
  const UserDetailsScreen({
    super.key,
    required this.user,
    required this.apiClient,
  });

  final Map<String, dynamic> user;
  final ApiClient apiClient;

  @override
  State<UserDetailsScreen> createState() => _UserDetailsScreenState();
}

class _UserDetailsScreenState extends State<UserDetailsScreen> {
  List<Map<String, dynamic>> _memberships = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchMemberships();
  }

  Future<void> _fetchMemberships() async {
    try {
      final data = await widget.apiClient.listUserMemberships(widget.user['id'] as int);
      setState(() {
        _memberships = data;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar participações: $e'.toUpperCase())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userName = '${widget.user['first_name'] ?? ''} ${widget.user['last_name'] ?? ''}';
    final role = widget.user['role'] ?? 'agente';
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PERFIL DO USUÁRIO'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Row(
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: pcdfGold.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.person, size: 40, color: pcdfGold),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName.trim().isEmpty ? widget.user['username'].toString().toUpperCase() : userName.toUpperCase(),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                      ),
                      Text(
                        '@${widget.user['username']}'.toUpperCase(),
                        style: const TextStyle(color: Colors.grey, fontSize: 13, letterSpacing: 1.0),
                      ),
                      if (widget.user['registration_number'] != null && widget.user['registration_number'].toString().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'MATRÍCULA: ${widget.user['registration_number']}'.toUpperCase(),
                            style: const TextStyle(color: Colors.grey, fontSize: 12, letterSpacing: 1.0),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: pcdfGold.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          role.toString().toUpperCase(),
                          style: const TextStyle(
                            color: pcdfGold,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Text(
              'HISTÓRICO DE ATUAÇÕES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: pcdfGold))
                : _memberships.isEmpty
                    ? const Center(
                        child: Text(
                          'NENHUMA PARTICIPAÇÃO ENCONTRADA',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _memberships.length,
                        separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                        itemBuilder: (context, index) {
                          final membership = _memberships[index];
                          final opName = membership['operation_name'] ?? 'Operação #${membership['operation']}';
                          final teamName = membership['team_name'] ?? 'Sem equipe';

                          return InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => OperationDetailsScreen(
                                    operationId: membership['operation'],
                                    apiClient: widget.apiClient,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF5F5F7),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.shield_outlined, color: pcdfGold, size: 20),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          opName.toUpperCase(),
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.1),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'EQUIPE: $teamName'.toUpperCase(),
                                          style: const TextStyle(color: Colors.grey, fontSize: 11, letterSpacing: 1.0),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        (membership['role_display'] ?? 'Agente').toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      if (membership['is_primary'] == true)
                                        const Padding(
                                          padding: EdgeInsets.only(top: 2),
                                          child: Text(
                                            'RESPONSÁVEL',
                                            style: TextStyle(fontSize: 9, color: pcdfGold, fontWeight: FontWeight.w900),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  const Icon(Icons.chevron_right, color: Color(0xFFEEEEEE), size: 20),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
