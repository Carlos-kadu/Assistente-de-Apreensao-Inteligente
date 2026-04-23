import 'package:flutter/material.dart';
import '../services/api_client.dart';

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
          SnackBar(content: Text('Erro ao carregar participações: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userName = '${widget.user['first_name'] ?? ''} ${widget.user['last_name'] ?? ''}';
    final role = widget.user['role'] ?? 'agente';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes do usuário'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cabeçalho com informações básicas
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: Colors.grey[100],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userName.trim().isEmpty ? widget.user['username'] : userName,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                Text('Username: ${widget.user['username']}'),
                Text('E-mail: ${widget.user['email'] ?? 'Não informado'}'),
                const SizedBox(height: 8),
                Chip(
                  label: Text(role.toString().toUpperCase()),
                  backgroundColor: role == 'delegado' ? Colors.blueGrey : Colors.grey[300],
                  labelStyle: TextStyle(color: role == 'delegado' ? Colors.white : Colors.black87),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'Operações e equipes',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _memberships.isEmpty
                    ? const Center(child: Text('Nenhuma participação encontrada.'))
                    : ListView.builder(
                        itemCount: _memberships.length,
                        itemBuilder: (context, index) {
                          final membership = _memberships[index];
                          // O serializer do backend já manda o ID da operação,
                          // vamos precisar de mais dados da operação no futuro se quisermos exibir o nome dela aqui.
                          // Por enquanto, vamos exibir o que temos no OperationMemberSerializer
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            child: ListTile(
                              leading: const Icon(Icons.assignment),
                              title: Text('Operação ID: ${membership['operation']}'),
                              subtitle: Text('Papel na equipe: ${membership['role_display']}'),
                              trailing: membership['is_primary'] == true
                                ? const Chip(label: Text('Responsável'), visualDensity: VisualDensity.compact)
                                : null,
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
