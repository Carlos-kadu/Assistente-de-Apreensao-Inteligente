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
  List<dynamic> _operationMembers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _loading = true);
    try {
      final op = await widget.apiClient.getOperation(widget.operationId);
      setState(() {
        _teams = op['teams'] ?? [];
        _operationMembers = op['members'] ?? [];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _deleteTeam(int teamId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('REMOVER EQUIPE', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        content: const Text('Tem certeza que deseja remover esta equipe?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCELAR', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('REMOVER', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await widget.apiClient.deleteTeam(teamId);
        _fetchData();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao remover: $e'.toUpperCase())));
      }
    }
  }

  Future<void> _editTeam(Map<String, dynamic> team) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TeamRegistrationScreen(
          operationId: widget.operationId,
          apiClient: widget.apiClient,
          teamToEdit: team,
        ),
      ),
    );
    if (result == true) _fetchData();
  }

  Future<void> _removeMember(int membershipId) async {
    try {
      await widget.apiClient.deleteTeamMember(membershipId);
      _fetchData();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao remover integrante: $e'.toUpperCase())));
    }
  }

  Future<void> _addMemberToTeam(int teamId) async {
    // Show a dialog to select from members not in this team
    final availableMembers = _operationMembers.where((m) => m['team'] != teamId).toList();

    if (availableMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Todos os agentes da operação já estão nesta equipe ou não há agentes disponíveis.'.toUpperCase())));
      return;
    }

    await showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'SELECIONAR AGENTE',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.2),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: availableMembers.length,
              separatorBuilder: (ctx, i) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final m = availableMembers[i];
                return ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    color: Colors.black.withOpacity(0.05),
                    child: const Icon(Icons.person_outline),
                  ),
                  title: Text(
                    (m['user_display'] ?? 'Usuário').toString().toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  subtitle: Text(
                    (m['role_display'] ?? 'Agente').toString().toUpperCase(),
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      // Actually we need to update the existing membership to point to this team
                      // Since our API currently has createTeamMember, we might need an update method
                      // or just create a new one if it's not already in the operation.
                      // But the member is already in the operation. So we update the membership.
                      // Wait, the backend OperationMemberViewSet has update.
                      // Let's check if we have updateMember in ApiClient.
                      // I'll add it to ApiClient if it's missing.

                      await widget.apiClient.updateTeamMember(
                        id: m['id'],
                        teamId: teamId,
                      );
                      _fetchData();
                    } catch (e) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao alocar: $e'.toUpperCase())));
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'GESTÃO DE EQUIPES',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.2),
        ),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : _teams.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: _teams.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final team = _teams[index];
                    final teamId = team['id'] as int;
                    final members = _operationMembers.where((m) => m['team'] == teamId).toList();

                    return Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
                        leading: Container(
                          width: 40,
                          height: 40,
                          color: pcdfGold.withOpacity(0.1),
                          child: const Icon(Icons.groups_outlined, color: pcdfGold),
                        ),
                        title: Text(
                          team['name'].toString().toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.1),
                        ),
                        subtitle: Text(
                          '${members.length} INTEGRANTES ALOCADOS',
                          style: const TextStyle(fontSize: 10, color: Colors.grey, letterSpacing: 1.0),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => _editTeam(team),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                              onPressed: () => _deleteTeam(teamId),
                            ),
                            const Icon(Icons.expand_more, color: Colors.grey),
                          ],
                        ),
                        children: [
                          Container(
                            width: double.infinity,
                            color: const Color(0xFFF5F5F7),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (team['description'] != null && team['description'].isNotEmpty) ...[
                                  Text(
                                    team['description'],
                                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'INTEGRANTES',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54, letterSpacing: 1.1),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _addMemberToTeam(teamId),
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('ADICIONAR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                                      style: TextButton.styleFrom(
                                        foregroundColor: pcdfGold,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(color: Color(0000000000)),
                                if (members.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8),
                                    child: Text('NENHUM AGENTE ALOCADO', style: TextStyle(color: Colors.grey, fontSize: 11, letterSpacing: 1.0)),
                                  )
                                else
                                  ...members.map((m) => ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: Container(
                                          width: 32,
                                          height: 32,
                                          color: Colors.black.withOpacity(0.05),
                                          child: const Icon(Icons.person_outline, size: 18),
                                        ),
                                        title: Text(
                                          (m['user_display'] ?? 'Usuário').toString().toUpperCase(),
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                        subtitle: Text(
                                          (m['role_display'] ?? 'Agente').toString().toUpperCase(),
                                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                                        ),
                                        trailing: IconButton(
                                          icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 18),
                                          onPressed: () => _removeMember(m['id']),
                                        ),
                                      )),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        elevation: 0,
        highlightElevation: 0,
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
          if (result == true) _fetchData();
        },
        label: const Text('NOVA EQUIPE', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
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
          Container(
            width: 80,
            height: 80,
            color: Colors.grey[100],
            child: Icon(Icons.group_off_outlined, size: 40, color: Colors.grey[400]),
          ),
          const SizedBox(height: 24),
          const Text(
            'NENHUMA EQUIPE CRIADA',
            style: TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 1.1),
          ),
          const SizedBox(height: 32),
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
              if (result == true) _fetchData();
            },
            icon: const Icon(Icons.add),
            label: const Text('CRIAR PRIMEIRA EQUIPE', style: TextStyle(letterSpacing: 1.1, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFBEA55A),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            ),
          ),
        ],
      ),
    );
  }
}
