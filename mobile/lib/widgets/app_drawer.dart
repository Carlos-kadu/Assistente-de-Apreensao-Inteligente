import 'package:flutter/material.dart';

import '../screens/home_screen.dart';
import '../screens/evidence_form_screen.dart';
import '../screens/list_screens/user_list_screen.dart';
import '../screens/list_screens/operation_list_screen.dart';
import '../screens/list_screens/category_list_screen.dart';
import '../screens/list_screens/checklist_list_screen.dart';
import '../services/api_client.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({
    super.key,
    required this.apiClient,
    required this.onLogout,
    this.selectedLabel,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;
  final String? selectedLabel;

  @override
  Widget build(BuildContext context) {
    const pcdfBlack = Color(0xFF0D0D0D);
    const pcdfGold = Color(0xFFBEA55A);

    return Drawer(
      elevation: 0,
      child: Container(
        color: Colors.white,
        child: Column(
          children: [
            DrawerHeader(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(),
              ),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/brasao-pcdf.png',
                    height: 56,
                    width: 56,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'PCDF\nCORF\nDIFRAUDES',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: pcdfBlack,
                            fontWeight: FontWeight.bold,
                            height: 1.3,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            _drawerItem(
              context,
              icon: Icons.home,
              label: 'Início',
              screen: HomeScreen(apiClient: apiClient, onLogout: onLogout),
              iconColor: pcdfGold,
            ),
            _drawerItem(
              context,
              icon: Icons.person_add_alt_1,
              label: 'Usuários',
              screen: UserListScreen(apiClient: apiClient, onLogout: onLogout),
              iconColor: pcdfGold,
            ),
            _drawerItem(
              context,
              icon: Icons.local_police,
              label: 'Operações',
              screen: OperationListScreen(apiClient: apiClient, onLogout: onLogout),
              iconColor: pcdfGold,
            ),
            _drawerItem(
              context,
              icon: Icons.inventory_2,
              label: 'Categorias',
              screen: CategoryListScreen(apiClient: apiClient, onLogout: onLogout),
              iconColor: pcdfGold,
            ),
            _drawerItem(
              context,
              icon: Icons.rule,
              label: 'Checklists',
              screen: ChecklistListScreen(apiClient: apiClient, onLogout: onLogout),
              iconColor: pcdfGold,
            ),
            _drawerItem(
              context,
              icon: Icons.phone_iphone,
              label: 'Auto de Celular',
              screen: EvidenceFormScreen(apiClient: apiClient, onLogout: onLogout),
              iconColor: pcdfGold,
            ),
            const Spacer(),
            ListTile(
              leading: const Icon(Icons.logout, color: Color(0xFFBEA55A)),
              title: const Text('Sair', style: TextStyle(color: Colors.black87)),
              onTap: () {
                Navigator.of(context).pop();
                onLogout();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Widget screen,
    required Color iconColor,
  }) {
    final bool selected = selectedLabel == label;
    return Container(
      decoration: selected
          ? BoxDecoration(
              color: const Color(0xFFFBF3D6),
              border: Border.all(color: const Color(0xFFD4B85A), width: 2),
              borderRadius: BorderRadius.circular(15),
            )
          : null,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: ListTile(
        leading: Icon(icon, color: selected ? const Color(0xFFD4B85A) : iconColor),
        title: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF0D0D0D) : Colors.black87,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        onTap: () {
          Navigator.of(context).pop();
          if (!selected) {
            Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => screen));
          }
        },
      ),
    );
  }
}