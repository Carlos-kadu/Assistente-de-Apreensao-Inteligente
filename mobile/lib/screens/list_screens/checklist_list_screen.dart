import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../widgets/app_drawer.dart';
import '../checklist_registration_screen.dart';

class ChecklistListScreen extends StatefulWidget {
  const ChecklistListScreen({super.key, required this.apiClient, required this.onLogout});

  final ApiClient apiClient;
  final VoidCallback onLogout;

  @override
  State<ChecklistListScreen> createState() => _ChecklistListScreenState();
}

class _ChecklistListScreenState extends State<ChecklistListScreen> {
  List<Map<String, dynamic>> _checklists = [];
  List<Map<String, dynamic>> _categories = [];
  bool _loading = true;
  bool _canManage = false;
  final TextEditingController _searchController = TextEditingController();
  bool? _isActiveFilter;
  int? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        widget.apiClient.listChecklists(
          name: _searchController.text,
          isActive: _isActiveFilter,
          categoryId: _selectedCategory,
        ),
        widget.apiClient.listCategories(),
        widget.apiClient.getCurrentUser(),
      ]);
      setState(() {
        _checklists = results[0] as List<Map<String, dynamic>>;
        _categories = results[1] as List<Map<String, dynamic>>;
        final me = results[2] as Map<String, dynamic>;
        _canManage = me['is_admin'] == true ||
            me['is_staff'] == true ||
            me['is_superuser'] == true ||
            me['role'] == 'delegado';
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERRO AO CARREGAR DADOS: $e'.toUpperCase()),
          ),
        );
      }
    }
  }

  Future<void> _fetchChecklists() async {
    setState(() => _loading = true);
    try {
      final checklists = await widget.apiClient.listChecklists(
        name: _searchController.text,
        isActive: _isActiveFilter,
        categoryId: _selectedCategory,
      );
      setState(() {
        _checklists = checklists;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERRO AO CARREGAR CHECKLISTS: $e'.toUpperCase()),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _duplicateChecklist(int id) async {
    try {
      await widget.apiClient.duplicateChecklist(id);
      _fetchChecklists();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('CHECKLIST DUPLICADO COM SUCESSO')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ERRO AO DUPLICAR: $e'.toUpperCase())),
        );
      }
    }
  }

  Future<void> _deleteChecklist(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('EXCLUIR CHECKLIST'),
        content: const Text('Tem certeza que deseja excluir este checklist? Esta ação não pode ser desfeita.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCELAR')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('EXCLUIR'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await widget.apiClient.deleteChecklist(id);
      _fetchChecklists();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('CHECKLIST EXCLUÍDO COM SUCESSO')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ERRO AO EXCLUIR: $e'.toUpperCase())),
        );
      }
    }
  }

  Future<void> _toggleStatus(Map<String, dynamic> checklist, bool value) async {
    try {
      await widget.apiClient.updateChecklist(
        id: checklist['id'] as int,
        categoryId: checklist['category'],
        name: checklist['name'] ?? '',
        description: checklist['description'] ?? '',
        estruturaJson: checklist['estrutura_json'] ?? {},
        isActive: value,
      );
      _fetchChecklists();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ERRO AO ALTERAR STATUS: $e'.toUpperCase())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'CHECKLISTS',
        ),
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Checklists',
      ),
      body: Column(
        children: [
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              onSubmitted: (_) => _fetchChecklists(),
              decoration: InputDecoration(
                hintText: 'BUSCAR CHECKLIST...',
                hintStyle: const TextStyle(fontSize: 12, letterSpacing: 1.1),
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send_rounded, size: 20, color: pcdfGold),
                  onPressed: _fetchChecklists,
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
              leading: const Icon(Icons.filter_list_rounded, size: 20, color: Colors.grey),
              title: const Text('FILTROS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
              shape: const Border(),
              collapsedShape: const Border(),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    children: [
                      DropdownButtonFormField<int?>(
                        initialValue: _selectedCategory,
                        style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(
                          labelText: 'CATEGORIA',
                          labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                        ),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('TODAS', style: TextStyle(fontSize: 11))),
                          ..._categories.map((c) => DropdownMenuItem(
                            value: c['id'] as int,
                            child: Text(c['name'].toString().toUpperCase(), style: const TextStyle(fontSize: 11)),
                          )),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _selectedCategory = value;
                          });
                          _fetchChecklists();
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<bool?>(
                        initialValue: _isActiveFilter,
                        style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(
                          labelText: 'STATUS DO CHECKLIST',
                          labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                        ),
                        items: const [
                          DropdownMenuItem(value: null, child: Text('TODOS', style: TextStyle(fontSize: 11))),
                          DropdownMenuItem(value: true, child: Text('ATIVOS', style: TextStyle(fontSize: 11))),
                          DropdownMenuItem(value: false, child: Text('INATIVOS', style: TextStyle(fontSize: 11))),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _isActiveFilter = value;
                          });
                          _fetchChecklists();
                        },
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
                    onRefresh: _fetchChecklists,
                    child: ListView.separated(
                      padding: const EdgeInsets.only(bottom: 104),
                      itemCount: _checklists.length,
                      separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                      itemBuilder: (context, index) {
                        final checklist = _checklists[index];
                        final name = checklist['name'] ?? 'Checklist';
                        final description = checklist['description'] ?? '';
                        final isActive = checklist['is_active'] ?? true;

                        return ListTile(
                          onTap: () async {
                            if (!_canManage) return;
                            final updated = await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => ChecklistRegistrationScreen(
                                  apiClient: widget.apiClient,
                                  onLogout: widget.onLogout,
                                  checklistToEdit: checklist,
                                ),
                              ),
                            );
                            if (updated == true) _fetchChecklists();
                          },
                          leading: Opacity(
                            opacity: isActive ? 1.0 : 0.5,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: pcdfGold.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.checklist_rounded,
                                color: pcdfGold,
                                size: 24,
                              ),
                            ),
                          ),
                          title: Text(
                            name.toUpperCase(),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              letterSpacing: 1.1,
                              color: isActive ? Colors.black : Colors.grey,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VERSÃO ${checklist['versao'] ?? 1}',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isActive ? pcdfGold : Colors.grey[400],
                                  letterSpacing: 1.1,
                                ),
                              ),
                              if (description.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    description.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isActive ? Colors.grey : Colors.grey[400],
                                      letterSpacing: 1.1,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_canManage) ...[
                                Switch(
                                  value: isActive,
                                  activeThumbColor: pcdfGold,
                                  onChanged: (val) =>
                                      _toggleStatus(checklist, val),
                                ),
                                PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert,
                                      color: Colors.grey),
                                  onSelected: (val) {
                                    if (val == 'duplicate') {
                                      _duplicateChecklist(checklist['id']);
                                    } else if (val == 'delete') {
                                      _deleteChecklist(checklist['id']);
                                    }
                                  },
                                  itemBuilder: (ctx) => [
                                    const PopupMenuItem(
                                      value: 'duplicate',
                                      child: Row(
                                        children: [
                                          Icon(Icons.copy_rounded, size: 18),
                                          SizedBox(width: 12),
                                          Text('DUPLICAR',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                    if (checklist['is_used'] == false)
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            Icon(Icons.delete_outline_rounded,
                                                size: 18, color: Colors.red),
                                            SizedBox(width: 12),
                                            Text('EXCLUIR',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.red)),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ] else if (!isActive)
                                const Icon(Icons.block,
                                    color: Colors.grey, size: 20),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: _canManage
          ? FloatingActionButton.extended(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => ChecklistRegistrationScreen(
                      apiClient: widget.apiClient,
                      onLogout: widget.onLogout,
                    ),
                  ),
                );
                _fetchChecklists();
              },
              label: const Text('NOVO CHECKLIST',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, letterSpacing: 1.1)),
              icon: const Icon(Icons.add),
              backgroundColor: pcdfGold,
              elevation: 0,
            )
          : null,
    );
  }
}
