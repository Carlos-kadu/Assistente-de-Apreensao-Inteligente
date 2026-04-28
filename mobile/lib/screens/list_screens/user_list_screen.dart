import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../widgets/app_drawer.dart';
import '../user_registration_screen.dart';
import '../user_details_screen.dart';

class UserListScreen extends StatefulWidget {
  const UserListScreen({super.key, required this.apiClient, required this.onLogout});

  final ApiClient apiClient;
  final VoidCallback onLogout;

  @override
  State<UserListScreen> createState() => _UserListScreenState();
}

class _UserListScreenState extends State<UserListScreen> {
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _filteredUsers = [];
  bool _loading = true;
  bool _isCurrentUserAdmin = false;
  final TextEditingController _searchController = TextEditingController();

  // Filtros
  String _selectedRoleFilter = 'Todos';
  bool? _isAdminFilter; // null = Todos, true = Sim, false = Não
  bool? _isActiveFilter; // null = Todos, true = Ativos, false = Inativos

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndFetch();
    _searchController.addListener(_filterUsers);
  }

  Future<void> _checkPermissionsAndFetch() async {
    try {
      final me = await widget.apiClient.getCurrentUser();
      if (mounted) {
        setState(() {
          _isCurrentUserAdmin = me['is_admin'] == true ||
                                me['is_staff'] == true ||
                                me['is_superuser'] == true;
        });
      }
    } catch (_) {}
    _fetchUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchUsers() async {
    setState(() => _loading = true);
    try {
      final users = await widget.apiClient.listUsers();
      setState(() {
        _users = users;
        _filterUsers();
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERRO AO CARREGAR USUÁRIOS: $e'.toUpperCase()),
          ),
        );
      }
    }
  }

  void _filterUsers() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredUsers = _users.where((user) {
        final username = (user['username'] ?? '').toString().toLowerCase();
        final firstName = (user['first_name'] ?? '').toString().toLowerCase();
        final lastName = (user['last_name'] ?? '').toString().toLowerCase();
        final role = (user['role'] ?? '').toString().toLowerCase();
        final isAdmin = user['is_admin'] as bool? ?? false;
        final isActive = user['is_active'] as bool? ?? true;

        final matchesSearch = username.contains(query) || firstName.contains(query) || lastName.contains(query);
        final matchesRole = _selectedRoleFilter == 'Todos' || role == _selectedRoleFilter.toLowerCase();
        final matchesAdmin = _isAdminFilter == null || isAdmin == _isAdminFilter;
        final matchesActive = _isActiveFilter == null || isActive == _isActiveFilter;

        return matchesSearch && matchesRole && matchesAdmin && matchesActive;
      }).toList();
    });
  }

  Future<void> _toggleUserStatus(Map<String, dynamic> user) async {
    final bool currentlyActive = user['is_active'] ?? true;
    final String action = currentlyActive ? 'inativar' : 'ativar';

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${action[0].toUpperCase()}${action.substring(1)} usuário'),
        content: Text('Deseja realmente $action o usuário ${user['username']}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(action[0].toUpperCase() + action.substring(1))),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await widget.apiClient.updateUser(
        id: user['id'] as int,
        username: user['username'] as String,
        firstName: user['first_name'] as String? ?? '',
        lastName: user['last_name'] as String? ?? '',
        email: user['email'] as String? ?? '',
        role: user['role'] as String? ?? 'agente',
        isAdmin: user['is_admin'] as bool? ?? false,
        isActive: !currentlyActive,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('USUÁRIO ${currentlyActive ? 'INATIVADO' : 'ATIVADO'} COM SUCESSO'),
          ),
        );
        _fetchUsers();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERRO AO ALTERAR STATUS: $e'.toUpperCase()),
          ),
        );
      }
    }
  }

  String _getInitials(Map<String, dynamic> user) {
    final firstName = user['first_name']?.toString() ?? '';
    final lastName = user['last_name']?.toString() ?? '';
    final username = user['username']?.toString() ?? '';

    if (firstName.isNotEmpty && lastName.isNotEmpty) {
      return '${firstName[0]}${lastName[0]}'.toUpperCase();
    } else if (firstName.isNotEmpty) {
      return firstName[0].toUpperCase();
    } else if (username.isNotEmpty) {
      return username[0].toUpperCase();
    }
    return '?';
  }

  String _toSentenceCase(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1).toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'USUÁRIOS',
        ),
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Usuários',
      ),
      body: Column(
        children: [
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'BUSCAR POR NOME OU USERNAME...',
                hintStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                prefixIcon: Icon(Icons.search, size: 20),
                filled: true,
                fillColor: Color(0xFFF5F5F7),
                contentPadding: EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: const Icon(Icons.filter_list_rounded, size: 20, color: Colors.grey),
              title: const Text('FILTROS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
              shape: const Border(),
              collapsedShape: const Border(),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        value: _selectedRoleFilter,
                        style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(
                          labelText: 'FUNÇÃO',
                          labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Todos', child: Text('TODAS AS FUNÇÕES', style: TextStyle(fontSize: 11))),
                          DropdownMenuItem(value: 'Agente', child: Text('AGENTE', style: TextStyle(fontSize: 11))),
                          DropdownMenuItem(value: 'Delegado', child: Text('DELEGADO', style: TextStyle(fontSize: 11))),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _selectedRoleFilter = value;
                              _filterUsers();
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<bool?>(
                              value: _isAdminFilter,
                              style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                              decoration: const InputDecoration(
                                labelText: 'ADMINISTRADOR',
                                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              items: const [
                                DropdownMenuItem(value: null, child: Text('TODOS', style: TextStyle(fontSize: 11))),
                                DropdownMenuItem(value: true, child: Text('SIM', style: TextStyle(fontSize: 11))),
                                DropdownMenuItem(value: false, child: Text('NÃO', style: TextStyle(fontSize: 11))),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _isAdminFilter = value;
                                  _filterUsers();
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<bool?>(
                              value: _isActiveFilter,
                              style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                              decoration: const InputDecoration(
                                labelText: 'STATUS',
                                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              items: const [
                                DropdownMenuItem(value: null, child: Text('TODOS', style: TextStyle(fontSize: 11))),
                                DropdownMenuItem(value: true, child: Text('ATIVOS', style: TextStyle(fontSize: 11))),
                                DropdownMenuItem(value: false, child: Text('INATIVOS', style: TextStyle(fontSize: 11))),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _isActiveFilter = value;
                                  _filterUsers();
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFEEEEEE)),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: pcdfGold))
                : RefreshIndicator(
                    onRefresh: _fetchUsers,
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: _filteredUsers.length,
                      separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                      itemBuilder: (context, index) {
                        final user = _filteredUsers[index];
                        final role = user['role'] ?? 'agente';
                        final isActive = user['is_active'] ?? true;
                        final isAdmin = user['is_admin'] ?? false;
                        final fullName = '${user['first_name'] ?? ''} ${user['last_name'] ?? ''}'.trim();
                        final displayName = (fullName.isNotEmpty ? fullName : user['username']).toString().toUpperCase();

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          leading: Opacity(
                            opacity: isActive ? 1.0 : 0.5,
                            child: Stack(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F7),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _getInitials(user),
                                    style: const TextStyle(
                                      color: pcdfGold,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                                if (isAdmin)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: pcdfGold,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.star, size: 8, color: Colors.white),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          title: Text(
                            displayName,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              letterSpacing: 1.1,
                              color: isActive ? Colors.black : Colors.grey[500],
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '@${user['username']} • ${role.toString()}'.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                                color: isActive ? Colors.grey : Colors.grey[400],
                              ),
                            ),
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => UserDetailsScreen(
                                  user: user,
                                  apiClient: widget.apiClient,
                                ),
                              ),
                            );
                          },
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!isActive)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  margin: const EdgeInsets.only(right: 8),
                                  color: Colors.red.withOpacity(0.05),
                                  child: const Text('INATIVO', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.red, letterSpacing: 1.0)),
                                ),
                              if (_isCurrentUserAdmin)
                                PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert_rounded, color: Colors.grey),
                                  onSelected: (value) async {
                                    if (value == 'edit') {
                                      final updated = await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (context) => UserRegistrationScreen(
                                            apiClient: widget.apiClient,
                                            onLogout: widget.onLogout,
                                            userToEdit: user,
                                          ),
                                        ),
                                      );
                                      if (updated == true) _fetchUsers();
                                    } else if (value == 'toggle_status') {
                                      _toggleUserStatus(user);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit_outlined, size: 18),
                                          SizedBox(width: 12),
                                          Text('EDITAR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'toggle_status',
                                      child: Row(
                                        children: [
                                          Icon(isActive ? Icons.person_off_outlined : Icons.person_add_outlined, size: 18),
                                          SizedBox(width: 12),
                                          Text(isActive ? 'INATIVAR' : 'ATIVAR', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              else
                                const Icon(Icons.chevron_right, color: Color(0xFFEEEEEE)),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: _isCurrentUserAdmin
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => UserRegistrationScreen(
                      apiClient: widget.apiClient,
                      onLogout: widget.onLogout,
                    ),
                  ),
                );
                if (created == true) {
                  _fetchUsers();
                }
              },
              label: const Text('NOVO USUÁRIO', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
              icon: const Icon(Icons.person_add_rounded),
              backgroundColor: pcdfGold,
              elevation: 0,
            )
          : null,
    );
  }
}
