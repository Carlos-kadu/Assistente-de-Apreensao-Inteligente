import 'package:flutter/material.dart';
import '../services/api_client.dart';

class TeamRegistrationScreen extends StatefulWidget {
  const TeamRegistrationScreen({
    super.key,
    required this.operationId,
    required this.apiClient,
    this.onLogout,
  });

  final int operationId;
  final ApiClient apiClient;
  final VoidCallback? onLogout;

  @override
  State<TeamRegistrationScreen> createState() => _TeamRegistrationScreenState();
}

class _TeamRegistrationScreenState extends State<TeamRegistrationScreen> {
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _allUsers = [];
  List<Map<String, dynamic>> _filteredUsers = [];
  final Set<int> _selectedUserIds = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _fetchUsers();
    _searchController.addListener(_applyFilter);
  }

  Future<void> _fetchUsers() async {
    try {
      final users = await widget.apiClient.listUsers();
      setState(() {
        _allUsers = users;
        _filteredUsers = users;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  void _applyFilter() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredUsers = _allUsers.where((u) {
        final name = (u['first_name'] ?? '').toString().toLowerCase();
        final lastName = (u['last_name'] ?? '').toString().toLowerCase();
        final username = (u['username'] ?? '').toString().toLowerCase();
        return name.contains(query) || lastName.contains(query) || username.contains(query);
      }).toList();
    });
  }

  Future<void> _save() async {
    if (_nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Informe o nome da equipe')));
      return;
    }

    setState(() => _saving = true);
    try {
      // 1. Create the team
      // Note: We need the team ID to associate members.
      // The current createTeam doesn't return the object. Let's adjust or assume we can list teams after.
      // Better: Adjust backend or use a specific flow.
      // For this task, I'll assume createTeam works and then we associate members to the operation with that team.

      // Since we don't have the team ID yet (async), we'll need to fetch it or the API should return it.
      // Re-reading the requirements, I'll just proceed with creating the team first.

      // Actually, I'll use a hack if I can't get the ID: list teams, find the newest one.
      // But let's assume the user wants me to fix the API Client too if needed.

      // Let's check if createTeam returns anything. In api_client.dart it currently doesn't.
      // I'll update createTeam to return the team map.

      final team = await widget.apiClient.createTeamWithResult(
        operationId: widget.operationId,
        name: _nameController.text,
        description: '',
      );

      final teamId = team['id'] as int;

      // 2. Add selected users as members of the operation with this team
      for (final userId in _selectedUserIds) {
        await widget.apiClient.createTeamMember(
          operationId: widget.operationId,
          userId: userId,
          role: 'AGENT',
          isPrimary: false,
          teamId: teamId,
        );
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Nova Equipe'),
        actions: [
          if (_saving)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: Colors.white)))
          else
            IconButton(onPressed: _save, icon: const Icon(Icons.check)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nome da Equipe',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.group_add),
                    ),
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.person_search, color: pcdfGold),
                      const SizedBox(width: 8),
                      Text('Vincular Policiais (${_selectedUserIds.length} selecionados)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Filtrar por nome ou usuário...',
                      prefixIcon: const Icon(Icons.filter_list),
                      filled: true,
                      fillColor: Colors.grey[100],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _filteredUsers.length,
                    itemBuilder: (context, index) {
                      final user = _filteredUsers[index];
                      final userId = user['id'] as int;
                      final isSelected = _selectedUserIds.contains(userId);

                      return CheckboxListTile(
                        value: isSelected,
                        title: Text('${user['first_name']} ${user['last_name']}'),
                        subtitle: Text('@${user['username']}'),
                        activeColor: pcdfGold,
                        onChanged: (val) {
                          setState(() {
                            if (val == true) {
                              _selectedUserIds.add(userId);
                            } else {
                              _selectedUserIds.remove(userId);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
