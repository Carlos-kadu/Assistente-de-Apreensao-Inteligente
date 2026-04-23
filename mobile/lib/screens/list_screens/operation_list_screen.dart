import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/api_client.dart';
import '../../widgets/app_drawer.dart';
import '../operation_details_screen.dart';
import '../operation_registration_screen.dart';

class OperationListScreen extends StatefulWidget {
  const OperationListScreen({super.key, required this.apiClient, required this.onLogout});

  final ApiClient apiClient;
  final VoidCallback onLogout;

  @override
  State<OperationListScreen> createState() => _OperationListScreenState();
}

class _OperationListScreenState extends State<OperationListScreen> {
  List<Map<String, dynamic>> _operations = [];
  List<Map<String, dynamic>> _filteredOperations = [];
  bool _loading = true;
  bool _canManageOperations = false;
  final TextEditingController _searchController = TextEditingController();

  // Filtros
  bool? _isClosedFilter; // null = Todas, true = Encerradas, false = Ativas

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndFetch();
    _searchController.addListener(_filterOperations);
  }

  Future<void> _checkPermissionsAndFetch() async {
    try {
      final me = await widget.apiClient.getCurrentUser();
      final role = me['role']?.toString().toLowerCase() ?? 'agente';
      final isAdmin = me['is_admin'] == true ||
                      me['is_staff'] == true ||
                      me['is_superuser'] == true;
      if (mounted) {
        setState(() {
          _canManageOperations = isAdmin || role == 'delegado';
        });
      }
    } catch (_) {}
    _fetchOperations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchOperations() async {
    setState(() => _loading = true);
    try {
      final operations = await widget.apiClient.listOperations();
      setState(() {
        _operations = operations;
        _filterOperations();
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar operações: $e')),
        );
      }
    }
  }

  void _filterOperations() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredOperations = _operations.where((op) {
        final name = (op['name'] ?? '').toString().toLowerCase();
        final city = (op['city'] ?? '').toString().toLowerCase();
        final state = (op['state'] ?? '').toString().toLowerCase();
        final isClosed = op['is_closed'] as bool? ?? false;

        final matchesSearch = name.contains(query) || city.contains(query) || state.contains(query);
        final matchesStatus = _isClosedFilter == null || isClosed == _isClosedFilter;

        return matchesSearch && matchesStatus;
      }).toList();
    });
  }

  Future<void> _toggleOperationStatus(Map<String, dynamic> op) async {
    final bool isClosed = op['is_closed'] ?? false;
    final String action = isClosed ? 'reabrir' : 'encerrar';

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${action[0].toUpperCase()}${action.substring(1)} operação'),
        content: Text('Deseja realmente $action a operação "${op['name']}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action[0].toUpperCase() + action.substring(1)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      if (isClosed) {
        await widget.apiClient.reopenOperation(op['id'] as int);
      } else {
        await widget.apiClient.closeOperation(op['id'] as int);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Operação ${isClosed ? 'reaberta' : 'encerrada'} com sucesso.')),
        );
        _fetchOperations();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao alterar status: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Operações'),
        elevation: 0,
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Operações',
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
                hintText: 'Buscar por nome ou cidade',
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
                child: DropdownButtonFormField<bool?>(
                  value: _isClosedFilter,
                  decoration: const InputDecoration(
                    labelText: 'Status da Operação',
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Todas')),
                    DropdownMenuItem(value: false, child: Text('Em andamento')),
                    DropdownMenuItem(value: true, child: Text('Encerradas')),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _isClosedFilter = value;
                      _filterOperations();
                    });
                  },
                ),
              ),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _fetchOperations,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      itemCount: _filteredOperations.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final op = _filteredOperations[index];
                        final name = op['name'] ?? 'Operação';
                        final city = op['city'] ?? '';
                        final state = op['state'] ?? '';

                        String displayDate = '';
                        if (op['date'] != null) {
                          try {
                            final parsedDate = DateTime.parse(op['date'].toString());
                            displayDate = DateFormat('dd/MM/yyyy').format(parsedDate);
                          } catch (_) {
                            displayDate = op['date'].toString();
                          }
                        }

                        final isClosed = op['is_closed'] ?? false;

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
                            leading: CircleAvatar(
                              radius: 24,
                              backgroundColor: pcdfGold.withOpacity(0.12),
                              child: Icon(
                                isClosed ? Icons.lock_rounded : Icons.assignment_rounded,
                                color: pcdfGold,
                              ),
                            ),
                            title: Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Color(0xFF2D3142),
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '$displayDate • $city-$state',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => OperationDetailsScreen(
                                    operationId: op['id'] as int,
                                    apiClient: widget.apiClient,
                                  ),
                                ),
                              );
                            },
                            trailing: _canManageOperations
                                ? PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert_rounded, color: Colors.grey),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                    onSelected: (value) async {
                                      if (value == 'edit') {
                                        final updated = await Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (context) => OperationRegistrationScreen(
                                              apiClient: widget.apiClient,
                                              onLogout: widget.onLogout,
                                              operationToEdit: op,
                                            ),
                                          ),
                                        );
                                        if (updated == true) _fetchOperations();
                                      } else if (value == 'toggle_status') {
                                        _toggleOperationStatus(op);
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
                                          leading: Icon(isClosed ? Icons.lock_open_rounded : Icons.lock_outline_rounded),
                                          title: Text(isClosed ? 'Reabrir' : 'Encerrar'),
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
      floatingActionButton: _canManageOperations
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => OperationRegistrationScreen(
                      apiClient: widget.apiClient,
                      onLogout: widget.onLogout,
                    ),
                  ),
                );
                if (created == true) _fetchOperations();
              },
              label: const Text('Nova operação', style: TextStyle(fontWeight: FontWeight.bold)),
              icon: const Icon(Icons.add_rounded),
              elevation: 4,
            )
          : null,
    );
  }
}
