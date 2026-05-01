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
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchChecklists();
  }

  Future<void> _fetchChecklists() async {
    setState(() => _loading = true);
    try {
      final checklists = await widget.apiClient.listChecklists();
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

  void _filterChecklists() {
    // Implementar se necessário futuramente, por enquanto apenas recarrega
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

  Future<void> _toggleStatus(Map<String, dynamic> checklist, bool value) async {
    try {
      await widget.apiClient.updateChecklist(
        id: checklist['id'] as int,
        categoryId: checklist['category'],
        name: checklist['name'] ?? '',
        description: checklist['description'] ?? '',
        estruturaJson: checklist['estrutura_json'] ?? {},
        isDefault: checklist['is_default'] ?? false,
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
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : RefreshIndicator(
              onRefresh: _fetchChecklists,
              child: ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: _checklists.length,
                separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                itemBuilder: (context, index) {
                  final checklist = _checklists[index];
                  final name = checklist['name'] ?? 'Checklist';
                  final description = checklist['description'] ?? '';
                  final isDefault = checklist['is_default'] == true;
                  final isBase = checklist['is_base'] == true;
                  final isActive = checklist['is_active'] ?? true;

                  return ListTile(
                    onTap: () async {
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
                          color: pcdfGold.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isBase ? Icons.account_tree_rounded : (isDefault ? Icons.star_rounded : Icons.checklist_rounded),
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
                        if (isBase)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text('FORMULÁRIO BASE', style: TextStyle(fontSize: 9, color: Colors.blue, fontWeight: FontWeight.bold)),
                          ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: isActive,
                          activeColor: pcdfGold,
                          onChanged: (val) => _toggleStatus(checklist, val),
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert, color: Colors.grey),
                          onSelected: (val) {
                            if (val == 'duplicate') {
                              _duplicateChecklist(checklist['id']);
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'duplicate',
                              child: Row(
                                children: [
                                  Icon(Icons.copy_rounded, size: 18),
                                  SizedBox(width: 12),
                                  Text('DUPLICAR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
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
        label: const Text('NOVO CHECKLIST', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        icon: const Icon(Icons.add),
        backgroundColor: pcdfGold,
        elevation: 0,
      ),
    );
  }
}
