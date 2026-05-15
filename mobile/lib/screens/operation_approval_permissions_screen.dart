import 'package:flutter/material.dart';
import '../services/api_client.dart';

class OperationApprovalPermissionsScreen extends StatefulWidget {
  const OperationApprovalPermissionsScreen({
    super.key,
    required this.operationId,
    required this.apiClient,
  });

  final int operationId;
  final ApiClient apiClient;

  @override
  State<OperationApprovalPermissionsScreen> createState() => _OperationApprovalPermissionsScreenState();
}

class _OperationApprovalPermissionsScreenState extends State<OperationApprovalPermissionsScreen> {
  List<Map<String, dynamic>> _permissions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _loading = true);
    try {
      final permissions = await widget.apiClient.listOperationApprovalPermissions(operationId: widget.operationId);
      if (!mounted) return;
      setState(() {
        _permissions = permissions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO CARREGAR PERMISSÕES: $e'.toUpperCase())),
      );
    }
  }

  Future<void> _grantPermissions() async {
    final selectedUsers = await showModalBottomSheet<List<Map<String, dynamic>>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _UserSearchSheet(
        apiClient: widget.apiClient,
        operationId: widget.operationId,
      ),
    );

    if (selectedUsers == null || selectedUsers.isEmpty) return;

    final List<int> userIds = selectedUsers.map((u) => u['id'] as int).toList();

    setState(() => _loading = true);
    try {
      await widget.apiClient.grantOperationApprovalPermissionsBulk(
        operationId: widget.operationId,
        userIds: userIds,
      );
      if (!mounted) return;
      await _fetchData();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO CONCEDER PERMISSÕES: $e'.toUpperCase())),
      );
    }
  }

  Future<void> _revokePermission(int permissionId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('REVOGAR PERMISSÃO'),
        content: const Text('Tem certeza que deseja revogar a permissão deste usuário?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('REVOGAR'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await widget.apiClient.revokeOperationApprovalPermission(permissionId);
      if (!mounted) return;
      await _fetchData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO REVOGAR PERMISSÃO: $e'.toUpperCase())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('PERMISSÕES DE APROVAÇÃO'),
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : RefreshIndicator(
              onRefresh: _fetchData,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    color: Colors.white,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'GESTÃO DE APROVADORES',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'USUÁRIOS COM ESTA PERMISSÃO PODEM FINALIZAR E APROVAR AUTOS DE APREENSÃO NESTA OPERAÇÃO ESPECÍFICA.',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Text(
                      'USUÁRIOS AUTORIZADOS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
                    ),
                  ),
                  Expanded(
                    child: _permissions.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_user_outlined, size: 64, color: Colors.grey.shade300),
                                const SizedBox(height: 16),
                                const Text(
                                  'NENHUMA PERMISSÃO CONCEDIDA',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: _permissions.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final permission = _permissions[index];
                              final userDisplay = permission['user_display']?.toString() ?? 'USUÁRIO';
                              final role = permission['user_role']?.toString() ?? '-';
                              final grantedBy = permission['granted_by_display']?.toString();

                              return Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 4, offset: const Offset(0, 2)),
                                  ],
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  leading: CircleAvatar(
                                    backgroundColor: pcdfGold.withValues(alpha: 0.1),
                                    child: const Icon(Icons.person, color: pcdfGold),
                                  ),
                                  title: Text(userDisplay.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'FUNÇÃO: ${role.toUpperCase()}\nPOR: ${(grantedBy ?? '-').toUpperCase()}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                  trailing: IconButton(
                                    onPressed: () => _revokePermission(permission['id'] as int),
                                    icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _grantPermissions,
        backgroundColor: pcdfGold,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('CONCEDER PERMISSÃO', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
      ),
    );
  }
}

class _UserSearchSheet extends StatefulWidget {
  final ApiClient apiClient;
  final int operationId;

  const _UserSearchSheet({required this.apiClient, required this.operationId});

  @override
  State<_UserSearchSheet> createState() => _UserSearchSheetState();
}

class _UserSearchSheetState extends State<_UserSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _users = [];
  final List<Map<String, dynamic>> _selectedUsers = [];
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _searchUsers('');
  }

  Future<void> _searchUsers(String query) async {
    setState(() => _searching = true);
    try {
      final users = await widget.apiClient.listUsers(
        search: query,
        isActive: true,
        excludeOperationPermission: widget.operationId,
      );
      setState(() {
        _users = users;
        _searching = false;
      });
    } catch (e) {
      setState(() => _searching = false);
    }
  }

  void _toggleUser(Map<String, dynamic> user) {
    setState(() {
      final index = _selectedUsers.indexWhere((u) => u['id'] == user['id']);
      if (index >= 0) {
        _selectedUsers.removeAt(index);
      } else {
        _selectedUsers.add(user);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          const Text('SELECIONAR USUÁRIOS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Pesquisar por nome ou matrícula...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
              onSubmitted: _searchUsers,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _searching
                ? const Center(child: CircularProgressIndicator())
                : _users.isEmpty
                    ? const Center(child: Text('NENHUM USUÁRIO ENCONTRADO'))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: _users.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final user = _users[index];
                          final fullName = '${user['first_name']} ${user['last_name']}'.trim();
                          final display = fullName.isEmpty ? user['username'] : fullName;
                          final role = user['role']?.toString() ?? '-';
                          final isSelected = _selectedUsers.any((u) => u['id'] == user['id']);

                          return CheckboxListTile(
                            value: isSelected,
                            onChanged: (_) => _toggleUser(user),
                            activeColor: pcdfGold,
                            title: Text(display.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            subtitle: Text(role.toUpperCase(), style: const TextStyle(fontSize: 11)),
                            secondary: CircleAvatar(
                              backgroundColor: Colors.grey.shade100,
                              child: const Icon(Icons.person, color: Colors.grey, size: 20),
                            ),
                          );
                        },
                      ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2))],
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _selectedUsers.isEmpty ? null : () => Navigator.pop(context, _selectedUsers),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pcdfGold,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _selectedUsers.isEmpty
                      ? 'SELECIONE USUÁRIOS'
                      : 'CONCEDER PARA ${_selectedUsers.length} USUÁRIO(S)',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
