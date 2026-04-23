import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'team_registration_screen.dart';

class OperationTeamsScreen extends StatefulWidget {
  const OperationTeamsScreen({super.key, required this.operationId, required this.apiClient});
  final int operationId;
  final ApiClient apiClient;

  @override
  State<OperationTeamsScreen> createState() => _OperationTeamsScreenState();
}

class _OperationTeamsScreenState extends State<OperationTeamsScreen> {
  List<dynamic> _teams = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchTeams();
  }

  Future<void> _fetchTeams() async {
    setState(() => _loading = true);
    try {
      final op = await widget.apiClient.getOperation(widget.operationId);
      setState(() {
        _teams = op['teams'] ?? [];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        title: const Text('Equipes da Operação'),
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _teams.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _teams.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final team = _teams[index];
                    final members = (team['members'] as List? ?? []);

                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        border: Border.all(color: pcdfGold.withOpacity(0.2)),
                      ),
                      child: ExpansionTile(
                        leading: CircleAvatar(
                          backgroundColor: pcdfGold.withOpacity(0.1),
                          child: const Icon(Icons.groups, color: pcdfGold),
                        ),
                        title: Text(team['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        subtitle: Text('${members.length} integrantes'),
                        children: [
                          if (members.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Text('Nenhum policial alocado nesta equipe.', style: TextStyle(fontStyle: FontStyle.italic)),
                            )
                          else
                            ...members.map((m) {
                              final user = m['user_details'] ?? {};
                              return ListTile(
                                leading: const Icon(Icons.person, size: 20),
                                title: Text('${user['first_name']} ${user['last_name']}'),
                                subtitle: Text(m['role_display'] ?? 'Agente'),
                              );
                            }),
                        ],
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TeamRegistrationScreen(
                operationId: widget.operationId,
                apiClient: widget.apiClient,
              ),
            ),
          );
          if (result == true) _fetchTeams();
        },
        label: const Text('Nova Equipe'),
        icon: const Icon(Icons.add),
        backgroundColor: pcdfGold,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.group_off, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          const Text('Nenhuma equipe cadastrada', style: TextStyle(fontSize: 18, color: Colors.grey, fontWeight: FontWeight.w500)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => TeamRegistrationScreen(
                    operationId: widget.operationId,
                    apiClient: widget.apiClient,
                  ),
                ),
              );
              if (result == true) _fetchTeams();
            },
            icon: const Icon(Icons.add),
            label: const Text('Cadastrar Primeira Equipe'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFBEA55A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}
