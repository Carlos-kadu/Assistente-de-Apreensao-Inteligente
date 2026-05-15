import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/app_drawer.dart';

import '../screens/list_screens/operation_list_screen.dart';
import '../screens/list_screens/checklist_list_screen.dart';
import '../screens/list_screens/user_list_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.apiClient,
    required this.onLogout,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _stats;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    setState(() => _loading = true);
    try {
      final stats = await widget.apiClient.getSystemStats();
      setState(() {
        _stats = stats;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    const pcdfBlack = Color(0xFF0D0D0D);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('DASHBOARD OPERACIONAL'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchStats,
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sair',
            onPressed: widget.onLogout,
          ),
        ],
      ),
      drawer: AppDrawer(
        apiClient: widget.apiClient,
        onLogout: widget.onLogout,
        selectedLabel: 'Início',
      ),
      body: RefreshIndicator(
        onRefresh: _fetchStats,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'ESTATÍSTICAS DO SISTEMA',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
            ),
            const SizedBox(height: 16),
            _buildKpiGrid(pcdfGold),
            const SizedBox(height: 32),
            const Text(
              'ACESSOS RÁPIDOS',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
            ),
            const SizedBox(height: 16),
            _buildQuickAccess(context, pcdfGold, pcdfBlack),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiGrid(Color gold) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.5,
      children: [
        _kpiCard('AUTOS', _stats?['seizure_records_count']?.toString() ?? '0', Icons.assignment_outlined, gold),
        _kpiCard('OPERAÇÕES', _stats?['operations_count']?.toString() ?? '0', Icons.local_police_outlined, gold),
        _kpiCard('ITENS', _stats?['seizure_items_count']?.toString() ?? '0', Icons.inventory_2_outlined, gold),
        _kpiCard('ALVOS', _stats?['suspect_count'] ?? _stats?['suspects_count']?.toString() ?? '0', Icons.person_search_outlined, gold),
      ],
    );
  }

  Widget _kpiCard(String label, String value, IconData icon, Color gold) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
              Icon(icon, size: 16, color: gold),
            ],
          ),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildQuickAccess(BuildContext context, Color gold, Color black) {
    return Column(
      children: [
        _quickAccessItem(
          context,
          'GESTÃO DE OPERAÇÕES',
          'Visualize e crie novas missões em campo',
          Icons.map_outlined,
          OperationListScreen(apiClient: widget.apiClient, onLogout: widget.onLogout),
        ),
        const SizedBox(height: 12),
        _quickAccessItem(
          context,
          'MODELOS DE CHECKLIST',
          'Configure formulários de apreensão técnicos',
          Icons.rule_folder_outlined,
          ChecklistListScreen(apiClient: widget.apiClient, onLogout: widget.onLogout),
        ),
        const SizedBox(height: 12),
        _quickAccessItem(
          context,
          'CONTROLE DE USUÁRIOS',
          'Gerencie permissões e efetivo policial',
          Icons.people_alt_outlined,
          UserListScreen(apiClient: widget.apiClient, onLogout: widget.onLogout),
        ),
      ],
    );
  }

  Widget _quickAccessItem(BuildContext context, String title, String subtitle, IconData icon, Widget screen) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: ListTile(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => screen)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFBEA55A).withValues(alpha: 0.1),
          child: Icon(icon, color: const Color(0xFFBEA55A)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      ),
    );
  }
}
