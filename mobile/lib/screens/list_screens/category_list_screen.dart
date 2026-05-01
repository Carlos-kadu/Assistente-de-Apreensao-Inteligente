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
  List<Map<String, dynamic>> _filteredCategories = [];
  bool _loading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchCategories();
    _searchController.addListener(_filterCategories);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterCategories() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredCategories = _categories.where((category) {
        final name = (category['name'] ?? '').toString().toLowerCase();
        final description = (category['description'] ?? '').toString().toLowerCase();
        return name.contains(query) || description.contains(query);
      }).toList();
    });
  }

  Future<void> _fetchCategories() async {
    setState(() => _loading = true);
    try {
      final categories = await widget.apiClient.listCategories();
      setState(() {
        _categories = categories;
        _filterCategories();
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
              decoration: const InputDecoration(
                hintText: 'BUSCAR CATEGORIA...',
                hintStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                prefixIcon: Icon(Icons.search, size: 20),
                filled: true,
                fillColor: Color(0xFFF5F5F7),
                contentPadding: EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: pcdfGold))
                : RefreshIndicator(
                    onRefresh: _fetchCategories,
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: _filteredCategories.length,
                      separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                      itemBuilder: (context, index) {
                        final category = _filteredCategories[index];
                        final name = category['name'] ?? 'Categoria';
                        final description = category['description'] ?? '';
                        final isDefault = category['is_default'] == true;
                        final isActive = category['is_active'] ?? true;

                        return ListTile(
                          onTap: () async {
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
                                color: pcdfGold.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                isDefault ? Icons.star_rounded : Icons.category_rounded,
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
                              if (isDefault)
                                const Padding(
                                  padding: EdgeInsets.only(right: 8),
                                  child: Icon(Icons.check_circle, color: Colors.green, size: 20),
                                ),
                              Switch(
                                value: isActive,
                                activeColor: pcdfGold,
                                onChanged: (value) async {
                                  try {
                                    await widget.apiClient.updateCategory(
                                      id: category['id'] as int,
                                      name: name,
                                      description: description,
                                      isDefault: isDefault,
                                      isActive: value,
                                    );
                                    _fetchCategories();
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('ERRO AO ALTERAR STATUS: $e'.toUpperCase())),
                                      );
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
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
        label: const Text('NOVA CATEGORIA', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        icon: const Icon(Icons.add),
        backgroundColor: pcdfGold,
        elevation: 0,
      ),
    );
  }
}
