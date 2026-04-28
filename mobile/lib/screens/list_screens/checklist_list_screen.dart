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
                    leading: Container(
                      width: 48,
                      height: 48,
                      color: pcdfGold.withOpacity(0.05),
                      child: Icon(
                        isDefault ? Icons.star_rounded : Icons.checklist_rounded,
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
