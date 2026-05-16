import 'dart:async';

import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../widgets/app_drawer.dart';
import '../category_registration_screen.dart';

class CategoryListScreen extends StatefulWidget {
  const CategoryListScreen({super.key, required this.apiClient, required this.onLogout});

  final ApiClient apiClient;
  final VoidCallback onLogout;

  @override
  State<CategoryListScreen> createState() => _CategoryListScreenState();
}

class _CategoryListScreenState extends State<CategoryListScreen> {
  List<Map<String, dynamic>> _categories = [];
  bool _loading = true;
  bool _canManage = false;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool? _isActiveFilter;

  @override
  void initState() {
    super.initState();
    _fetchCategories();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      _fetchCategories();
    });
  }

  Future<void> _fetchCategories() async {
    setState(() => _loading = true);
    try {
      final me = await widget.apiClient.getCurrentUser();
      final categories = await widget.apiClient.listCategories(
        name: _searchController.text,
        isActive: _isActiveFilter,
      );
      setState(() {
        _canManage = me['is_admin'] == true ||
            me['is_staff'] == true ||
            me['is_superuser'] == true ||
            me['role'] == 'delegado';
        _categories = categories;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERRO AO CARREGAR CATEGORIAS: $e'.toUpperCase()),
          ),
        );
      }
    }
  }

  Future<void> _deleteCategory(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('EXCLUIR CATEGORIA',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        content: const Text('Tem certeza que deseja excluir esta categoria?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCELAR',
                style:
                    TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('EXCLUIR',
                style:
                    TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await widget.apiClient.deleteCategory(id);
        _fetchCategories();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('ERRO AO EXCLUIR: $e'.toUpperCase())));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'CATEGORIAS',
        ),
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Categorias',
      ),
      body: Column(
        children: [
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              onSubmitted: (_) => _fetchCategories(),
              decoration: InputDecoration(
                hintText: 'BUSCAR CATEGORIA...',
                hintStyle: const TextStyle(fontSize: 12, letterSpacing: 1.1),
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send_rounded, size: 20, color: pcdfGold),
                  onPressed: _fetchCategories,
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
                  child: DropdownButtonFormField<bool?>(
                    initialValue: _isActiveFilter,
                    style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      labelText: 'STATUS DA CATEGORIA',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                    ),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('TODAS', style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: true, child: Text('ATIVAS', style: TextStyle(fontSize: 11))),
                      DropdownMenuItem(value: false, child: Text('INATIVAS', style: TextStyle(fontSize: 11))),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _isActiveFilter = value;
                      });
                      _fetchCategories();
                    },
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
                    onRefresh: _fetchCategories,
                    child: ListView.separated(
                      padding: const EdgeInsets.only(bottom: 104),
                      itemCount: _categories.length,
                      separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                      itemBuilder: (context, index) {
                        final category = _categories[index];
                        final name = category['name'] ?? 'Categoria';
                        final description = category['description'] ?? '';
                        final isActive = category['is_active'] ?? true;

                        return ListTile(
                          onTap: () async {
                            if (!_canManage) return;
                            final updated = await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => CategoryRegistrationScreen(
                                  apiClient: widget.apiClient,
                                  onLogout: widget.onLogout,
                                  categoryToEdit: category,
                                ),
                              ),
                            );
                            if (updated == true) _fetchCategories();
                          },
                          leading: Opacity(
                            opacity: isActive ? 1.0 : 0.5,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: pcdfGold.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.category_rounded,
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
                          subtitle: description.isNotEmpty
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    description.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isActive ? Colors.grey : Colors.grey[400],
                                      letterSpacing: 1.1,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_canManage) ...[
                                if ((category['checklists_count'] ?? 0) == 0)
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red, size: 20),
                                    onPressed: () =>
                                        _deleteCategory(category['id'] as int),
                                  ),
                                Switch(
                                  value: isActive,
                                  activeThumbColor: pcdfGold,
                                  onChanged: (value) async {
                                    try {
                                      await widget.apiClient.updateCategory(
                                        id: category['id'] as int,
                                        name: name,
                                        description: description,
                                        isActive: value,
                                      );
                                      if (!mounted) return;
                                      _fetchCategories();
                                    } catch (e) {
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                            content: Text(
                                                'ERRO AO ALTERAR STATUS: $e'
                                                    .toUpperCase())),
                                      );
                                    }
                                  },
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
                    builder: (context) => CategoryRegistrationScreen(
                      apiClient: widget.apiClient,
                      onLogout: widget.onLogout,
                    ),
                  ),
                );
                _fetchCategories();
              },
              label: const Text('NOVA CATEGORIA',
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
