import 'package:flutter/material.dart';
import '../services/api_client.dart';

class TeamRegistrationScreen extends StatefulWidget {
  const TeamRegistrationScreen({
    super.key,
    required this.operationId,
    required this.apiClient,
    this.onLogout,
    this.teamToEdit,
  });

  final int operationId;
  final ApiClient apiClient;
  final VoidCallback? onLogout;
  final Map<String, dynamic>? teamToEdit;

  @override
  State<TeamRegistrationScreen> createState() => _TeamRegistrationScreenState();
}

class _TeamRegistrationScreenState extends State<TeamRegistrationScreen> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _allUsers = [];
  List<Map<String, dynamic>> _filteredUsers = [];
  final Set<int> _selectedUserIds = {};
  bool _canManageMembers = false;
  bool _loading = true;
  bool _saving = false;
  bool get _isEditing => widget.teamToEdit != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _nameController.text = widget.teamToEdit!['name'] ?? '';
      _descriptionController.text = widget.teamToEdit!['description'] ?? '';
    }
    _fetchUsers();
    _searchController.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchUsers() async {
    try {
      final me = await widget.apiClient.getCurrentUser();
      final isAdmin = me['is_admin'] == true ||
          me['is_staff'] == true ||
          me['is_superuser'] == true;

      if (!isAdmin || _isEditing) {
        setState(() {
          _canManageMembers = isAdmin;
          _loading = false;
        });
        return;
      }

      final users = await widget.apiClient.listUsers();
      final op = await widget.apiClient.getOperation(widget.operationId);
      final opMemberUserIds =
          (op['members'] as List? ?? []).map((m) => m['user'] as int).toSet();

      setState(() {
        _canManageMembers = true;
        _allUsers = users.where((u) => !opMemberUserIds.contains(u['id'])).toList();
        _filteredUsers = _allUsers;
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
        final firstName = (u['first_name'] ?? '').toString().toLowerCase();
        final lastName = (u['last_name'] ?? '').toString().toLowerCase();
        final fullName = '$firstName $lastName'.trim();
        final username = (u['username'] ?? '').toString().toLowerCase();
        return firstName.contains(query) ||
               lastName.contains(query) ||
               fullName.contains(query) ||
               username.contains(query);
      }).toList();
    });
  }

  Future<void> _save() async {
    if (_nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('INFORME O NOME DA EQUIPE'),
      ));
      return;
    }

    setState(() => _saving = true);
    _showLoadingOverlay();
    try {
      if (_isEditing) {
        await widget.apiClient.updateTeam(
          id: widget.teamToEdit!['id'],
          name: _nameController.text,
          description: _descriptionController.text,
        );
      } else {
        final team = await widget.apiClient.createTeamWithResult(
          operationId: widget.operationId,
          name: _nameController.text,
          description: _descriptionController.text,
        );

        final teamId = team['id'] as int;

        if (_canManageMembers && _selectedUserIds.isNotEmpty) {
          await widget.apiClient.createTeamMembersBulk(
            operationId: widget.operationId,
            teamId: teamId,
            userIds: _selectedUserIds.toList(),
          );
        }
      }

      _hideLoadingOverlay();
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      _hideLoadingOverlay();
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('ERRO AO SALVAR: $e'.toUpperCase()),
        ));
      }
    }
  }

  void _showLoadingOverlay() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return const PopScope(
          canPop: false,
          child: Center(
            child: CircularProgressIndicator(color: Color(0xFFBEA55A)),
          ),
        );
      },
    );
  }

  void _hideLoadingOverlay() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          (_isEditing ? 'Editar Equipe' : 'Nova Equipe').toUpperCase(),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('SALVAR',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1.1)),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : Column(
              children: [
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('DADOS DA EQUIPE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2)),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'NOME DA EQUIPE',
                          labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          floatingLabelStyle: TextStyle(color: pcdfGold),
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'DESCRIÇÃO (OPCIONAL)',
                          labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          floatingLabelStyle: TextStyle(color: pcdfGold),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_isEditing && _canManageMembers) ...[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('VINCULAR POLICIAIS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey, letterSpacing: 1.2)),
                            const Spacer(),
                            TextButton(
                              onPressed: _filteredUsers.isEmpty ? null : () {
                                setState(() {
                                  final allFilteredSelected = _filteredUsers.every((u) => _selectedUserIds.contains(u['id']));
                                  if (allFilteredSelected) {
                                    for (var u in _filteredUsers) {
                                      _selectedUserIds.remove(u['id']);
                                    }
                                  } else {
                                    for (var u in _filteredUsers) {
                                      _selectedUserIds.add(u['id']);
                                    }
                                  }
                                });
                              },
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 30), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                              child: Text(
                                _filteredUsers.isNotEmpty && _filteredUsers.every((u) => _selectedUserIds.contains(u['id'])) ? 'DESMARCAR' : 'TODOS',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: pcdfGold.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text('${_selectedUserIds.length} SELECIONADOS', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: pcdfGold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _searchController,
                        decoration: const InputDecoration(
                          hintText: 'FILTRAR POR NOME...',
                          hintStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                          prefixIcon: Icon(Icons.search, size: 20),
                          contentPadding: EdgeInsets.zero,
                        ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: _filteredUsers.length,
                      separatorBuilder: (ctx, i) => const Divider(height: 1, indent: 24),
                      itemBuilder: (context, index) {
                        final user = _filteredUsers[index];
                        final userId = user['id'] as int;
                        final isSelected = _selectedUserIds.contains(userId);

                        return CheckboxListTile(
                          value: isSelected,
                          title: Text(
                            '${user['first_name'] ?? ''} ${user['last_name'] ?? ''}'.toUpperCase(),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                          ),
                          subtitle: Text('@${user['username']}'.toUpperCase(), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                          activeColor: pcdfGold,
                          controlAffinity: ListTileControlAffinity.leading,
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
                ] else
                  const Expanded(
                    child: Center(
                      child: Text(
                        'PARA GERENCIAR MEMBROS,\nUSE A TELA DE LISTAGEM DE EQUIPES.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2, height: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
