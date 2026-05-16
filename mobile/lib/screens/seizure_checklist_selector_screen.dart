import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'seizure_registration_screen.dart';

class SeizureChecklistSelectorScreen extends StatefulWidget {
  const SeizureChecklistSelectorScreen({
    super.key,
    this.apiClient,
    this.operationId,
    this.seizureRecordId,
    this.suspectId,
  });

  final ApiClient? apiClient;
  final int? operationId;
  final int? seizureRecordId;
  final int? suspectId;

  @override
  State<SeizureChecklistSelectorScreen> createState() => _SeizureChecklistSelectorScreenState();
}

class _SeizureChecklistSelectorScreenState extends State<SeizureChecklistSelectorScreen> {
  List<Map<String, dynamic>> _filteredChecklists = [];
  List<Map<String, dynamic>> _categories = [];
  int? _selectedCategory;
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.apiClient != null && widget.operationId != null && widget.seizureRecordId != null) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    final apiClient = widget.apiClient;
    final operationId = widget.operationId;
    final seizureRecordId = widget.seizureRecordId;
    if (apiClient == null || operationId == null || seizureRecordId == null) {
      setState(() => _loading = false);
      return;
    }

    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        apiClient.listChecklists(
          name: _searchController.text,
          categoryId: _selectedCategory,
          isActive: true,
          categoryIsActive: true,
        ),
        apiClient.listCategories(isActive: true),
      ]);

      setState(() {
        _filteredChecklists = results[0];
        _categories = results[1];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ERRO AO CARREGAR DADOS: $e'.toUpperCase())),
        );
      }
    }
  }

  Future<void> _fetchChecklists() async {
    final apiClient = widget.apiClient;
    if (apiClient == null) return;

    setState(() => _loading = true);
    try {
      final checklists = await apiClient.listChecklists(
        name: _searchController.text,
        categoryId: _selectedCategory,
        isActive: true,
        categoryIsActive: true,
      );
      setState(() {
        _filteredChecklists = checklists;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ERRO AO CARREGAR CHECKLISTS: $e'.toUpperCase())),
        );
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showCategorySelectionSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return _CategorySelectionSheet(
          categories: _categories,
          selectedId: _selectedCategory,
          onSelected: (id) {
            setState(() => _selectedCategory = id);
            _fetchChecklists();
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    if (widget.apiClient == null || widget.operationId == null || widget.seizureRecordId == null) {
      return const Scaffold(
        body: Center(
          child: Text('TELA DE CHECKLIST INDISPONÍVEL'),
        ),
      );
    }

    final apiClient = widget.apiClient!;
    final operationId = widget.operationId!;
    final seizureRecordId = widget.seizureRecordId!;

    final selectedCategoryName = _selectedCategory == null
        ? 'TODAS AS CATEGORIAS'
        : _categories.firstWhere((c) => c['id'] == _selectedCategory, orElse: () => {})['name']?.toString().toUpperCase() ?? 'TODAS AS CATEGORIAS';

    return Scaffold(
      appBar: AppBar(
        title: const Text('SELECIONAR CHECKLIST'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        onSubmitted: (_) => _fetchChecklists(),
                        decoration: InputDecoration(
                          hintText: 'BUSCAR CHECKLIST...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.send_rounded, size: 20, color: pcdfGold),
                            onPressed: _fetchChecklists,
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(vertical: 0),
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _showCategorySelectionSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.filter_list, size: 20, color: Colors.grey),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  selectedCategoryName,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const Icon(Icons.arrow_drop_down, color: Colors.grey),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: _filteredChecklists.isEmpty
                      ? const Center(child: Text('NENHUM CHECKLIST ENCONTRADO', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)))
                      : ListView.separated(
                          itemCount: _filteredChecklists.length,
                          separatorBuilder: (context, index) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final checklist = _filteredChecklists[index];
                            return ListTile(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => SeizureRegistrationScreen(
                                      apiClient: apiClient,
                                      operationId: operationId,
                                      seizureRecordId: seizureRecordId,
                                      suspectId: widget.suspectId,
                                      checklist: checklist,
                                    ),
                                  ),
                                );
                              },
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: pcdfGold.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.description_outlined, color: pcdfGold),
                              ),
                              title: Text(checklist['name'].toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              subtitle: Text(
                                'VERSÃO ${checklist['versao'] ?? 1} • ${checklist['description']?.toString().toUpperCase() ?? 'SEM DESCRIÇÃO'}',
                                style: const TextStyle(fontSize: 10, color: Colors.grey),
                              ),
                              trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _CategorySelectionSheet extends StatefulWidget {
  final List<Map<String, dynamic>> categories;
  final int? selectedId;
  final Function(int?) onSelected;

  const _CategorySelectionSheet({
    required this.categories,
    this.selectedId,
    required this.onSelected,
  });

  @override
  State<_CategorySelectionSheet> createState() => _CategorySelectionSheetState();
}

class _CategorySelectionSheetState extends State<_CategorySelectionSheet> {
  late List<Map<String, dynamic>> _filteredCategories;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredCategories = widget.categories;
  }

  void _filter(String query) {
    setState(() {
      _filteredCategories = widget.categories.where((c) {
        final name = (c['name'] ?? '').toString().toLowerCase();
        final q = query.toLowerCase();
        return name.contains(q);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 24),
          const Text(
            'FILTRAR POR CATEGORIA',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.1),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            onChanged: _filter,
            decoration: InputDecoration(
              hintText: 'BUSCAR CATEGORIA...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [
                ListTile(
                  onTap: () {
                    widget.onSelected(null);
                    Navigator.pop(context);
                  },
                  leading: const CircleAvatar(backgroundColor: Colors.grey, child: Icon(Icons.category_outlined, color: Colors.white, size: 16)),
                  title: const Text('TODAS AS CATEGORIAS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  trailing: widget.selectedId == null ? const Icon(Icons.check_circle, color: pcdfGold) : null,
                ),
                const Divider(),
                ..._filteredCategories.map((c) {
                  final bool isSelected = widget.selectedId == c['id'];
                  return ListTile(
                    onTap: () {
                      widget.onSelected(c['id'] as int);
                      Navigator.pop(context);
                    },
                    leading: CircleAvatar(
                      backgroundColor: pcdfGold.withValues(alpha: 0.1),
                      child: const Icon(Icons.category, color: pcdfGold, size: 16),
                    ),
                    title: Text(c['name'].toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    trailing: isSelected ? const Icon(Icons.check_circle, color: pcdfGold) : null,
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
