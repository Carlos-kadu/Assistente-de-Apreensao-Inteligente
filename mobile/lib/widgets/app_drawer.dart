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
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/brasao-pcdf.png',
                    height: 60,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'PCDF - CORF - DIFRAUDES',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: pcdfBlack,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                    textAlign: TextAlign.center,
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
            const Divider(height: 1, color: Color(0xFFEEEEEE)),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.grey, size: 22),
              title: const Text(
                'SAIR',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 1.1,
                ),
              ),
              onTap: () {
                Navigator.of(context).pop();
                onLogout();
              },
            ),
            const SizedBox(height: 16),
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
          ? const BoxDecoration(
              color: Color(0xFFF5F5F7),
              border: Border(
                left: BorderSide(color: Color(0xFFBEA55A), width: 4),
              ),
            )
          : null,
      margin: const EdgeInsets.symmetric(vertical: 2),
      child: ListTile(
        leading: Icon(
          icon,
          color: selected ? const Color(0xFFBEA55A) : Colors.grey[600],
          size: 22,
        ),
        title: Text(
          label.toUpperCase(),
          style: TextStyle(
            color: selected ? const Color(0xFF0D0D0D) : Colors.grey[800],
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            fontSize: 12,
            letterSpacing: 1.1,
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