import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'seizure_registration_screen.dart';

class SeizureChecklistSelectorScreen extends StatefulWidget {
  const SeizureChecklistSelectorScreen({
    super.key,
    required this.apiClient,
    required this.operationId,
    this.suspectId,
  });

  final ApiClient apiClient;
  final int operationId;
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
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        widget.apiClient.listChecklists(
          name: _searchController.text,
          categoryId: _selectedCategory,
          isActive: true, // Only active for selection
        ),
        widget.apiClient.listCategories(),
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
    setState(() => _loading = true);
    try {
      final checklists = await widget.apiClient.listChecklists(
        name: _searchController.text,
        categoryId: _selectedCategory,
        isActive: true,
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

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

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
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: const Text('TODOS'),
                                selected: _selectedCategory == null,
                                onSelected: (selected) {
                                  if (selected) {
                                    setState(() => _selectedCategory = null);
                                    _fetchChecklists();
                                  }
                                },
                                selectedColor: pcdfGold.withOpacity(0.2),
                                checkmarkColor: pcdfGold,
                              ),
                            ),
                            ..._categories.map((cat) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(cat['name'].toString().toUpperCase()),
                                    selected: _selectedCategory == cat['id'],
                                    onSelected: (selected) {
                                      setState(() => _selectedCategory = selected ? cat['id'] : null);
                                      _fetchChecklists();
                                    },
                                    selectedColor: pcdfGold.withOpacity(0.2),
                                    checkmarkColor: pcdfGold,
                                  ),
                                )),
                          ],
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
                                      apiClient: widget.apiClient,
                                      operationId: widget.operationId,
                                      suspectId: widget.suspectId,
                                      checklist: checklist,
                                    ),
                                  ),
                                );
                              },
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: pcdfGold.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.description_outlined, color: pcdfGold),
                              ),
                              title: Text(checklist['name'].toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              subtitle: Text(
                                checklist['description']?.toString().toUpperCase() ?? 'SEM DESCRIÇÃO',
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
