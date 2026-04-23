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
          SnackBar(content: Text('Erro ao carregar usuários: $e')),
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
          SnackBar(content: Text('Usuário ${currentlyActive ? 'inativado' : 'ativado'} com sucesso.')),
        );
        _fetchUsers();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao alterar status: $e')),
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
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Usuários'),
        elevation: 0,
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Usuários',
      ),
      body: Column(
        children: [
          Container(
            color: Theme.of(context).appBarTheme.backgroundColor,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Buscar por nome ou username',
                hintStyle: const TextStyle(color: Colors.white70),
                prefixIcon: const Icon(Icons.search, color: Colors.white70),
                filled: true,
                fillColor: Colors.white.withOpacity(0.15),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
          ExpansionTile(
            leading: const Icon(Icons.filter_list_rounded),
            title: const Text('Filtros', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            shape: const Border(),
            collapsedShape: const Border(),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      value: _selectedRoleFilter,
                      decoration: const InputDecoration(
                        labelText: 'Função',
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Todos', child: Text('Todas as funções')),
                        DropdownMenuItem(value: 'Agente', child: Text('Agente')),
                        DropdownMenuItem(value: 'Delegado', child: Text('Delegado')),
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
                            decoration: const InputDecoration(
                              labelText: 'Administrador',
                              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            ),
                            items: const [
                              DropdownMenuItem(value: null, child: Text('Todos')),
                              DropdownMenuItem(value: true, child: Text('Sim')),
                              DropdownMenuItem(value: false, child: Text('Não')),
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
                            decoration: const InputDecoration(
                              labelText: 'Status',
                              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            ),
                            items: const [
                              DropdownMenuItem(value: null, child: Text('Todos')),
                              DropdownMenuItem(value: true, child: Text('Ativos')),
                              DropdownMenuItem(value: false, child: Text('Inativos')),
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
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _fetchUsers,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      itemCount: _filteredUsers.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final user = _filteredUsers[index];
                        final role = user['role'] ?? 'agente';
                        final isActive = user['is_active'] ?? true;
                        final isAdmin = user['is_admin'] ?? false;
                        final fullName = '${user['first_name'] ?? ''} ${user['last_name'] ?? ''}'.trim();
                        final displayName = fullName.isNotEmpty ? fullName : user['username'];

                        return Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F5F7),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: pcdfGold.withOpacity(0.12), width: 1),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                            leading: Opacity(
                              opacity: isActive ? 1.0 : 0.5,
                              child: Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: pcdfGold.withOpacity(0.12),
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
                                        padding: const EdgeInsets.all(3),
                                        decoration: BoxDecoration(
                                          color: pcdfGold,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2),
                                        ),
                                        child: const Icon(Icons.star, size: 10, color: Colors.white),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            title: Text(
                              displayName,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: isActive ? const Color(0xFF2D3142) : Colors.grey[500],
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Text(
                                    '@${user['username']}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isActive ? Colors.grey[600] : Colors.grey[400],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text('•', style: TextStyle(color: Colors.grey.withOpacity(0.5), fontSize: 10)),
                                  const SizedBox(width: 8),
                                  Text(
                                    _toSentenceCase(role.toString()),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: role == 'delegado' ? Colors.blueGrey[700] : Colors.grey[600],
                                    ),
                                  ),
                                  if (!isActive) ...[
                                    const SizedBox(width: 8),
                                    Text('•', style: TextStyle(color: Colors.grey.withOpacity(0.5), fontSize: 10)),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Inativo',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ],
                                ],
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
                            trailing: _isCurrentUserAdmin
                                ? PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert_rounded, color: Colors.grey),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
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
                                        child: ListTile(
                                          leading: Icon(Icons.edit_outlined),
                                          title: Text('Editar'),
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'toggle_status',
                                        child: ListTile(
                                          leading: Icon(isActive ? Icons.person_off_outlined : Icons.person_add_outlined),
                                          title: Text(isActive ? 'Inativar' : 'Ativar'),
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                    ],
                                  )
                                : null,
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
              label: const Text('Novo usuário', style: TextStyle(fontWeight: FontWeight.bold)),
              icon: const Icon(Icons.person_add_rounded),
              elevation: 4,
            )
          : null,
    );
  }
}
