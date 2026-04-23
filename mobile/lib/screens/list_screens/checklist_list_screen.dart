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
          SnackBar(content: Text('Erro ao carregar checklists: $e')),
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
        title: const Text('Checklists'),
        elevation: 0,
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Checklists',
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchChecklists,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: _checklists.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final checklist = _checklists[index];
                  final name = checklist['name'] ?? 'Checklist';
                  final description = checklist['description'] ?? '';
                  final isDefault = checklist['is_default'] == true;

                  return Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F7),
                      borderRadius: BorderRadius.circular(15),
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
                          isDefault ? Icons.star_rounded : Icons.checklist_rounded,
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
                      subtitle: description.isNotEmpty
                          ? Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                description,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            )
                          : null,
                      trailing: isDefault
                          ? const Icon(Icons.check_circle, color: Colors.green, size: 20)
                          : null,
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
        label: const Text('Novo Checklist', style: TextStyle(fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.add_rounded),
        elevation: 4,
      ),
    );
  }
}
