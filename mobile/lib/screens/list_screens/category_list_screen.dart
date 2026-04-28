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

  @override
  void initState() {
    super.initState();
    _fetchCategories();
  }

  Future<void> _fetchCategories() async {
    setState(() => _loading = true);
    try {
      final categories = await widget.apiClient.listCategories();
      setState(() {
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
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : RefreshIndicator(
              onRefresh: _fetchCategories,
              child: ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: _categories.length,
                separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  final name = category['name'] ?? 'Categoria';
                  final description = category['description'] ?? '';
                  final isDefault = category['is_default'] == true;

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
                    leading: Container(
                      width: 48,
                      height: 48,
                      color: pcdfGold.withOpacity(0.05),
                      child: Icon(
                        isDefault ? Icons.star_rounded : Icons.category_rounded,
                        color: pcdfGold,
                        size: 24,
                      ),
                    ),
                    title: Text(
                      name.toUpperCase(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 1.1,
                      ),
                    ),
                    subtitle: description.isNotEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              description.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                                letterSpacing: 1.1,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )
                        : null,
                    trailing: isDefault
                        ? const Icon(Icons.check_circle, color: Colors.green, size: 20)
                        : const Icon(Icons.chevron_right, color: Color(0xFFEEEEEE)),
                  );
                },
              ),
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
