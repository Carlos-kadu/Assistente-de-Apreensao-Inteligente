import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/api_client.dart';
import '../../widgets/app_drawer.dart';
import '../operation_details_screen.dart';
import '../operation_registration_screen.dart';

class OperationListScreen extends StatefulWidget {
  const OperationListScreen(
      {super.key, required this.apiClient, required this.onLogout});

  final ApiClient apiClient;
  final VoidCallback onLogout;

  @override
  State<OperationListScreen> createState() => _OperationListScreenState();
}

class _OperationListScreenState extends State<OperationListScreen> {
  List<Map<String, dynamic>> _operations = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasNextPage = false;
  bool _canManageOperations = false;
  int _page = 1;
  int _totalOperations = 0;
  final TextEditingController _searchController = TextEditingController();

  // Filtros
  bool? _isClosedFilter; // null = Todas, true = Encerradas, false = Ativas

  static const pcdfGold = Color(0xFFBEA55A);

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndFetch();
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
      final page = await widget.apiClient.listOperationsPage(
        name: _searchController.text,
        isClosed: _isClosedFilter,
      );
      setState(() {
        _operations = page.results;
        _page = 1;
        _totalOperations = page.count;
        _hasNextPage = page.hasNext;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERRO AO CARREGAR OPERAÇÕES: $e'.toUpperCase()),
          ),
        );
      }
    }
  }

  Future<void> _loadMoreOperations() async {
    if (_loadingMore || !_hasNextPage) return;

    setState(() => _loadingMore = true);
    try {
      final nextPage = _page + 1;
      final page = await widget.apiClient.listOperationsPage(
        name: _searchController.text,
        isClosed: _isClosedFilter,
        page: nextPage,
      );
      if (!mounted) return;
      setState(() {
        _operations = [..._operations, ...page.results];
        _page = nextPage;
        _totalOperations = page.count;
        _hasNextPage = page.hasNext;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ERRO AO CARREGAR MAIS OPERAÃ‡Ã•ES: $e'.toUpperCase()),
        ),
      );
    }
  }

  Future<void> _toggleOperationStatus(Map<String, dynamic> op) async {
    final bool isClosed = op['is_closed'] ?? false;
    final String action = isClosed ? 'reabrir' : 'encerrar';

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${action.toUpperCase()} OPERAÇÃO',
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        content: Text('Deseja realmente $action a operação "${op['name']}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCELAR',
                style:
                    TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action.toUpperCase(),
                style: TextStyle(
                    color: isClosed ? pcdfGold : Colors.red,
                    fontWeight: FontWeight.bold)),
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
          SnackBar(
            content: Text(
                'OPERAÇÃO ${isClosed ? 'REABERTA' : 'ENCERRADA'} COM SUCESSO'),
          ),
        );
        _fetchOperations();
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

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      appBar: AppBar(
        title: const Text('OPERAÇÕES POLICIAIS'),
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Operações',
      ),
      body: Column(
        children: [
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              onSubmitted: (_) => _fetchOperations(),
              decoration: InputDecoration(
                hintText: 'BUSCAR POR NOME OU CIDADE...',
                hintStyle: const TextStyle(fontSize: 12, letterSpacing: 1.1),
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: IconButton(
                  icon:
                      const Icon(Icons.send_rounded, size: 20, color: pcdfGold),
                  onPressed: _fetchOperations,
                ),
                filled: true,
                fillColor: const Color(0xFFF5F5F7),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: const Icon(Icons.filter_list_rounded,
                  size: 20, color: Colors.grey),
              title: const Text('FILTROS',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 1.1)),
              shape: const Border(),
              collapsedShape: const Border(),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: DropdownButtonFormField<bool?>(
                    value: _isClosedFilter,
                    style: const TextStyle(
                        color: Colors.black,
                        fontSize: 13,
                        fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      labelText: 'STATUS DA OPERAÇÃO',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: null,
                          child: Text('TODAS', style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(
                          value: false,
                          child: Text('EM ANDAMENTO',
                              style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(
                          value: true,
                          child: Text('ENCERRADAS',
                              style: TextStyle(fontSize: 11))),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _isClosedFilter = value;
                      });
                      _fetchOperations();
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFEEEEEE)),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: pcdfGold))
                : RefreshIndicator(
                    onRefresh: _fetchOperations,
                    child: ListView.separated(
                      padding: const EdgeInsets.only(bottom: 104),
                      itemCount: _operations.length + 1,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1, color: Color(0xFFEEEEEE)),
                      itemBuilder: (context, index) {
                        if (index == _operations.length) {
                          return _buildLoadMoreControl(pcdfGold);
                        }
                        final op = _operations[index];
                        final name = op['name'] ?? 'Operação';
                        final city = op['city'] ?? '';
                        final state = op['state'] ?? '';

                        String displayDate = '';
                        if (op['date'] != null) {
                          try {
                            final parsedDate =
                                DateTime.parse(op['date'].toString());
                            displayDate =
                                DateFormat('dd/MM/yyyy').format(parsedDate);
                          } catch (_) {
                            displayDate = op['date'].toString();
                          }
                        }

                        final isClosed = op['is_closed'] ?? false;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          leading: Container(
                            width: 48,
                            height: 48,
                            color: pcdfGold.withOpacity(0.05),
                            child: Icon(
                              isClosed
                                  ? Icons.lock_outline_rounded
                                  : Icons.shield_outlined,
                              color: pcdfGold,
                              size: 24,
                            ),
                          ),
                          title: Text(
                            name.toString().toUpperCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              letterSpacing: 1.1,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '$displayDate • $city-$state'.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                                letterSpacing: 1.0,
                              ),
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
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isClosed)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  margin: const EdgeInsets.only(right: 8),
                                  color: const Color(0xFFF5F5F7),
                                  child: const Text('ENCERRADA',
                                      style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.grey,
                                          letterSpacing: 1.0)),
                                ),
                              if (_canManageOperations)
                                PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert_rounded,
                                      color: Colors.grey),
                                  onSelected: (value) async {
                                    if (value == 'edit') {
                                      final updated =
                                          await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              OperationRegistrationScreen(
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
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit_outlined, size: 18),
                                          SizedBox(width: 12),
                                          Text('EDITAR',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'toggle_status',
                                      child: Row(
                                        children: [
                                          Icon(
                                              isClosed
                                                  ? Icons.lock_open_rounded
                                                  : Icons.lock_outline_rounded,
                                              size: 18),
                                          SizedBox(width: 12),
                                          Text(
                                              isClosed ? 'REABRIR' : 'ENCERRAR',
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              else
                                const Icon(Icons.chevron_right,
                                    color: Color(0xFFEEEEEE)),
                            ],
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
              label: const Text('NOVA OPERAÇÃO',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, letterSpacing: 1.1)),
              icon: const Icon(Icons.add),
              backgroundColor: pcdfGold,
              elevation: 0,
            )
          : null,
    );
  }

  Widget _buildLoadMoreControl(Color gold) {
    if (!_hasNextPage) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            'EXIBINDO ${_operations.length} DE $_totalOperations OPERAÃ‡Ã•ES',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _loadingMore ? null : _loadMoreOperations,
          icon: _loadingMore
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: gold),
                )
              : const Icon(Icons.expand_more),
          label: Text(
            _loadingMore ? 'CARREGANDO...' : 'CARREGAR MAIS OPERAÃ‡Ã•ES',
            style: const TextStyle(
                fontWeight: FontWeight.bold, letterSpacing: 1.0),
          ),
        ),
      ),
    );
  }
}
