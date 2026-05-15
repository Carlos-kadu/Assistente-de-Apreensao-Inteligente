import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'team_registration_screen.dart';
import 'suspect_registration_screen.dart';

class OperationTeamsScreen extends StatefulWidget {
  const OperationTeamsScreen(
      {super.key, required this.operationId, required this.apiClient});
  final int operationId;
  final ApiClient apiClient;

  @override
  State<OperationTeamsScreen> createState() => _OperationTeamsScreenState();
}

class _OperationTeamsScreenState extends State<OperationTeamsScreen> {
  List<dynamic> _teams = [];
  List<dynamic> _operationMembers = [];
  List<dynamic> _suspects = [];
  bool _loading = true;
  bool _canManageMembers = false;
  bool _loadingMoreMembers = false;
  bool _hasNextMembersPage = false;
  int _membersPage = 1;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _loading = true);
    try {
      final me = await widget.apiClient.getCurrentUser();
      final isAdmin = me['is_admin'] == true ||
          me['is_staff'] == true ||
          me['is_superuser'] == true ||
          me['role'] == 'delegado';
      final op = await widget.apiClient.getOperation(widget.operationId);
      final membersPage = await widget.apiClient.listOperationMembersPage(
        operationId: widget.operationId,
      );
      final suspects = await widget.apiClient.listSuspects(
        operationId: widget.operationId,
      );
      setState(() {
        _canManageMembers = isAdmin;
        _teams = op['teams'] ?? [];
        _operationMembers = membersPage.results;
        _suspects = suspects;
        _membersPage = 1;
        _hasNextMembersPage = membersPage.hasNext;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadMoreMembers() async {
    if (_loadingMoreMembers || !_hasNextMembersPage) return;

    setState(() => _loadingMoreMembers = true);
    try {
      final nextPage = _membersPage + 1;
      final membersPage = await widget.apiClient.listOperationMembersPage(
        operationId: widget.operationId,
        page: nextPage,
      );
      if (!mounted) return;
      setState(() {
        _operationMembers = [..._operationMembers, ...membersPage.results];
        _membersPage = nextPage;
        _hasNextMembersPage = membersPage.hasNext;
        _loadingMoreMembers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMoreMembers = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('ERRO AO CARREGAR MAIS INTEGRANTES: $e'.toUpperCase())),
      );
    }
  }

  Future<void> _deleteTeam(int teamId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('REMOVER EQUIPE',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        content: const Text('Tem certeza que deseja remover esta equipe?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCELAR',
                style:
                    TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('REMOVER',
                style:
                    TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await widget.apiClient.deleteTeam(teamId);
        _fetchData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Erro ao remover: $e'.toUpperCase())));
        }
      }
    }
  }

  Future<void> _editTeam(Map<String, dynamic> team) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TeamRegistrationScreen(
          operationId: widget.operationId,
          apiClient: widget.apiClient,
          teamToEdit: team,
        ),
      ),
    );
    if (result == true) _fetchData();
  }

  Future<void> _removeMembers(List<int> membershipIds) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('REMOVER INTEGRANTES',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        content: Text(
            'Deseja remover ${membershipIds.length} integrante(s) desta equipe?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCELAR',
                style:
                    TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('REMOVER',
                style:
                    TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      _showLoadingOverlay();
      try {
        await widget.apiClient.deleteTeamMembersBulk(membershipIds);
        _fetchData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Erro ao remover integrantes: $e'.toUpperCase())));
        }
      } finally {
        _hideLoadingOverlay();
      }
    }
  }

  Future<void> _manageTeamMembers(int teamId, String teamName,
      {required bool isAdding}) async {
    if (!_canManageMembers) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'APENAS ADMINISTRADORES PODEM ADICIONAR OU REMOVER INTEGRANTES.'),
        ));
      }
      return;
    }

    try {
      final allMembers = await widget.apiClient.listOperationMembers(
        operationId: widget.operationId,
      );
      if (mounted) {
        setState(() {
          _operationMembers = allMembers;
          _hasNextMembersPage = false;
        });
      }
    } catch (_) {}

    if (!isAdding) {
      final members =
          _operationMembers.where((m) => m['team'] == teamId).toList();
      if (members.isEmpty) {
        return;
      }

      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        builder: (ctx) {
          return _MemberSelectionSheet(
            title: 'REMOVER DA EQUIPE $teamName',
            members: members,
            onConfirm: (selectedIds) async {
              Navigator.pop(ctx);
              _showLoadingOverlay();
              try {
                await widget.apiClient.deleteTeamMembersBulk(selectedIds);
                _fetchData();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Erro ao processar: $e'.toUpperCase())));
                }
              } finally {
                _hideLoadingOverlay();
              }
            },
            confirmLabel: 'REMOVER',
            confirmColor: Colors.red,
          );
        },
      );
      return;
    }

    // Caso de Adicionar: Buscar usuários que não estão na operação
    _showLoadingOverlay();
    try {
      final allUsers = await widget.apiClient.listUsers();
      final opMemberUserIds =
          _operationMembers.map((m) => m['user'] as int).toSet();
      final availableUsers =
          allUsers.where((u) => !opMemberUserIds.contains(u['id'])).toList();

      _hideLoadingOverlay();

      if (availableUsers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'Não há agentes disponíveis no sistema para esta operação.'
                    .toUpperCase())));
        return;
      }

      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        builder: (ctx) {
          return _MemberSelectionSheet(
            title: 'ADICIONAR À EQUIPE $teamName',
            members: availableUsers
                .map((u) => {
                      'id': u['id'],
                      'user_display':
                          '${u['first_name'] ?? ''} ${u['last_name'] ?? ''}'
                                  .trim()
                                  .isEmpty
                              ? u['username']
                              : '${u['first_name'] ?? ''} ${u['last_name'] ?? ''}'
                                  .trim(),
                    })
                .toList(),
            onConfirm: (selectedUserIds) async {
              Navigator.pop(ctx);
              _showLoadingOverlay();
              try {
                await widget.apiClient.createTeamMembersBulk(
                  operationId: widget.operationId,
                  teamId: teamId,
                  userIds: selectedUserIds,
                );
                _fetchData();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Erro ao processar: $e'.toUpperCase())));
                }
              } finally {
                _hideLoadingOverlay();
              }
            },
            confirmLabel: 'ADICIONAR',
            confirmColor: const Color(0xFFBEA55A),
          );
        },
      );
    } catch (e) {
      _hideLoadingOverlay();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Erro ao carregar usuários: $e'.toUpperCase())));
      }
    }
  }

  Future<void> _manageTeamSuspects(int teamId, String teamName,
      {required bool isAdding}) async {
    if (!_canManageMembers) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('APENAS ADMINISTRADORES PODEM GERENCIAR ALVOS.'),
        ));
      }
      return;
    }

    if (!isAdding) {
      final teamSuspects = _suspects.where((s) => s['team'] == teamId).toList();
      if (teamSuspects.isEmpty) return;

      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        builder: (ctx) {
          return _MemberSelectionSheet(
            title: 'REMOVER ALVOS DA EQUIPE $teamName',
            members: teamSuspects
                .map((s) => {
                      'id': s['id'],
                      'user_display': s['name'],
                    })
                .toList(),
            onConfirm: (selectedIds) async {
              Navigator.pop(ctx);
              _showLoadingOverlay();
              try {
                await widget.apiClient.updateSuspectsTeamBulk(
                  suspectIds: selectedIds,
                  teamId: null,
                );
                _fetchData();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Erro ao processar: $e'.toUpperCase())));
                }
              } finally {
                _hideLoadingOverlay();
              }
            },
            confirmLabel: 'REMOVER',
            confirmColor: Colors.red,
          );
        },
      );
      return;
    }

    // Adicionar: Alvos da operação que não estão em nenhuma equipe
    final availableSuspects = _suspects.where((s) => s['team'] == null).toList();

    if (availableSuspects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('Não há alvos sem equipe nesta operação.'.toUpperCase())));
      return;
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx) {
        return _MemberSelectionSheet(
          title: 'ADICIONAR ALVOS À EQUIPE $teamName',
          members: availableSuspects
              .map((s) => {
                    'id': s['id'],
                    'user_display': s['name'],
                  })
              .toList(),
          onConfirm: (selectedIds) async {
            Navigator.pop(ctx);
            _showLoadingOverlay();
            try {
              await widget.apiClient.updateSuspectsTeamBulk(
                suspectIds: selectedIds,
                teamId: teamId,
              );
              _fetchData();
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('Erro ao processar: $e'.toUpperCase())));
              }
            } finally {
              _hideLoadingOverlay();
            }
          },
          confirmLabel: 'ADICIONAR',
          confirmColor: const Color(0xFFBEA55A),
        );
      },
    );
  }

  void _showLoadingOverlay() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return const PopScope(
          canPop: false,
          child: Center(
            child: CircularProgressIndicator(color: Color(0xFFBEA55A)),
          ),
        );
      },
    );
  }

  void _hideLoadingOverlay() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('GESTÃO DE EQUIPES'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : (_teams.isEmpty && !_suspects.any((s) => s['team'] == null))
              ? _buildEmptyState()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                  itemCount: _teams.length + (_suspects.any((s) => s['team'] == null) ? 1 : 0),
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    if (index == 0 && _suspects.any((s) => s['team'] == null)) {
                      return _buildUnassignedSuspectsSection(pcdfGold);
                    }

                    final teamIndex = _suspects.any((s) => s['team'] == null) ? index - 1 : index;
                    final team = _teams[teamIndex];
                    final teamId = team['id'] as int;
                    final members = _operationMembers
                        .where((m) => m['team'] == teamId)
                        .toList();
                    final teamSuspects = _suspects
                        .where((s) => s['team'] == teamId)
                        .toList();

                    return Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(
                            vertical: 4, horizontal: 0),
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: pcdfGold.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.groups_outlined,
                              color: pcdfGold),
                        ),
                        title: Text(
                          team['name'].toString().toUpperCase(),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              letterSpacing: 1.1),
                        ),
                        subtitle: Text(
                          '${members.length} INTEGRANTES ALOCADOS',
                          style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                              letterSpacing: 1.0),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_canManageMembers) ...[
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => _editTeam(team),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.red, size: 20),
                                onPressed: () => _deleteTeam(teamId),
                              ),
                            ],
                            const Icon(Icons.expand_more, color: Colors.grey),
                          ],
                        ),
                        children: [
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF9F9F9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (team['description'] != null &&
                                    team['description'].isNotEmpty) ...[
                                  Text(
                                    team['description'],
                                    style: const TextStyle(
                                        fontSize: 13, color: Colors.black87),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'INTEGRANTES',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black54,
                                            letterSpacing: 1.1),
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_canManageMembers &&
                                            members.isNotEmpty)
                                          TextButton.icon(
                                            onPressed: () => _manageTeamMembers(
                                                teamId, team['name'],
                                                isAdding: false),
                                            icon: const Icon(
                                                Icons.remove_circle_outline,
                                                size: 16,
                                                color: Colors.red),
                                            label: const Text('REMOVER',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    letterSpacing: 1.1,
                                                    color: Colors.red)),
                                          ),
                                        if (_canManageMembers)
                                          TextButton.icon(
                                            onPressed: () => _manageTeamMembers(
                                                teamId, team['name'],
                                                isAdding: true),
                                            icon:
                                                const Icon(Icons.add, size: 16),
                                            label: const Text('ADICIONAR',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    letterSpacing: 1.1)),
                                            style: TextButton.styleFrom(
                                                foregroundColor: pcdfGold),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                const Divider(height: 24),
                                if (members.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8),
                                    child: Text('NENHUM AGENTE ALOCADO',
                                        style: TextStyle(
                                            color: Colors.grey,
                                            fontSize: 11,
                                            letterSpacing: 1.0)),
                                  )
                                else
                                  ...members.map((m) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withOpacity(0.05),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: const Icon(
                                                  Icons.person_outline,
                                                  size: 18),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    (m['user_display'] ??
                                                            'Usuário')
                                                        .toString()
                                                        .toUpperCase(),
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      )),
                                _buildLoadMoreMembersControl(pcdfGold),
                                const SizedBox(height: 24),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'ALVOS (SUSPEITOS)',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black54,
                                            letterSpacing: 1.1),
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_canManageMembers &&
                                            teamSuspects.isNotEmpty)
                                          TextButton.icon(
                                            onPressed: () =>
                                                _manageTeamSuspects(
                                                    teamId, team['name'],
                                                    isAdding: false),
                                            icon: const Icon(
                                                Icons.remove_circle_outline,
                                                size: 16,
                                                color: Colors.red),
                                            label: const Text('REMOVER',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    letterSpacing: 1.1,
                                                    color: Colors.red)),
                                          ),
                                        if (_canManageMembers)
                                          TextButton.icon(
                                            onPressed: () =>
                                                _manageTeamSuspects(
                                                    teamId, team['name'],
                                                    isAdding: true),
                                            icon:
                                                const Icon(Icons.add, size: 16),
                                            label: const Text('ADICIONAR',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    letterSpacing: 1.1)),
                                            style: TextButton.styleFrom(
                                                foregroundColor: pcdfGold),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                const Divider(height: 24),
                                if (teamSuspects.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8),
                                    child: Text('NENHUM ALVO ALOCADO',
                                        style: TextStyle(
                                            color: Colors.grey,
                                            fontSize: 11,
                                            letterSpacing: 1.0)),
                                  )
                                else
                                  ...teamSuspects.map((s) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                color: Colors.red
                                                    .withOpacity(0.05),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: const Icon(
                                                  Icons.person_search_outlined,
                                                  size: 18,
                                                  color: Colors.red),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    s['name']
                                                        .toString()
                                                        .toUpperCase(),
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                  if (s['nickname'] != null &&
                                                      s['nickname']
                                                          .toString()
                                                          .isNotEmpty)
                                                    Text(
                                                      s['nickname']
                                                          .toString()
                                                          .toUpperCase(),
                                                      style: const TextStyle(
                                                          fontSize: 10,
                                                          color: Colors.grey),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      )),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
      floatingActionButton: _canManageMembers
          ? FloatingActionButton.extended(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => TeamRegistrationScreen(
                      operationId: widget.operationId,
                      apiClient: widget.apiClient,
                    ),
                  ),
                );
                if (result == true) _fetchData();
              },
              label: const Text('NOVA EQUIPE',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, letterSpacing: 1.1)),
              icon: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildUnassignedSuspectsSection(Color gold) {
    final unassigned = _suspects.where((s) => s['team'] == null).toList();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.1)),
      ),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: const Icon(Icons.person_search_outlined, color: Colors.red),
        title: Text(
          'ALVOS SEM EQUIPE (${unassigned.length})',
          style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: Colors.red,
              letterSpacing: 1.1),
        ),
        subtitle: const Text(
          'ESTES ALVOS PRECISAM SER ALOCADOS A UMA EQUIPE',
          style: TextStyle(fontSize: 10, color: Colors.redAccent),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...unassigned.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.person_outline,
                                size: 18, color: Colors.red),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s['name'].toString().toUpperCase(),
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                                if (s['nickname'] != null &&
                                    s['nickname'].toString().isNotEmpty)
                                  Text(
                                    s['nickname'].toString().toUpperCase(),
                                    style: const TextStyle(
                                        fontSize: 10, color: Colors.grey),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )),
                const SizedBox(height: 8),
                if (_canManageMembers)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SuspectRegistrationScreen(
                              operationId: widget.operationId,
                              apiClient: widget.apiClient,
                            ),
                          ),
                        );
                        if (result != null) _fetchData();
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('CADASTRAR NOVO ALVO'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadMoreMembersControl(Color gold) {
    if (!_hasNextMembersPage) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _loadingMoreMembers ? null : _loadMoreMembers,
          icon: _loadingMoreMembers
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: gold),
                )
              : const Icon(Icons.expand_more),
          label: Text(
            _loadingMoreMembers ? 'CARREGANDO...' : 'CARREGAR MAIS INTEGRANTES',
            style: const TextStyle(
                fontWeight: FontWeight.bold, letterSpacing: 1.0),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.group_off_outlined,
                size: 40, color: Colors.grey[400]),
          ),
          const SizedBox(height: 24),
          const Text(
            'NENHUMA EQUIPE CRIADA',
            style: TextStyle(
                fontSize: 14,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1),
          ),
          const SizedBox(height: 32),
          if (_canManageMembers)
            ElevatedButton.icon(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => TeamRegistrationScreen(
                      operationId: widget.operationId,
                      apiClient: widget.apiClient,
                    ),
                  ),
                );
                if (result == true) _fetchData();
              },
              icon: const Icon(Icons.add),
              label: const Text('CRIAR PRIMEIRA EQUIPE',
                  style: TextStyle(
                      letterSpacing: 1.1, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }
}

class _MemberSelectionSheet extends StatefulWidget {
  final String title;
  final List<dynamic> members;
  final Function(List<int> selectedIds) onConfirm;
  final String confirmLabel;
  final Color confirmColor;

  const _MemberSelectionSheet({
    required this.title,
    required this.members,
    required this.onConfirm,
    required this.confirmLabel,
    required this.confirmColor,
  });

  @override
  State<_MemberSelectionSheet> createState() => _MemberSelectionSheetState();
}

class _MemberSelectionSheetState extends State<_MemberSelectionSheet> {
  final TextEditingController _searchController = TextEditingController();
  final Set<int> _selectedIds = {};
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final filteredMembers = widget.members.where((m) {
      final name = (m['user_display'] ?? '').toString().toLowerCase();
      return name.contains(_searchQuery);
    }).toList();

    final allFilteredSelected = filteredMembers.isNotEmpty &&
        filteredMembers.every((m) => _selectedIds.contains(m['id']));

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    widget.title.toUpperCase(),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 1.2),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'PESQUISAR AGENTE...',
                      prefixIcon: const Icon(Icons.search),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      fillColor: const Color(0xFFF5F5F7),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) =>
                        setState(() => _searchQuery = val.toLowerCase()),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: filteredMembers.isEmpty
                      ? null
                      : () {
                          setState(() {
                            if (allFilteredSelected) {
                              for (var m in filteredMembers) {
                                _selectedIds.remove(m['id']);
                              }
                            } else {
                              for (var m in filteredMembers) {
                                _selectedIds.add(m['id']);
                              }
                            }
                          });
                        },
                  child: Text(
                    allFilteredSelected ? 'DESMARCAR' : 'TODOS',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 20),
          Expanded(
            child: filteredMembers.isEmpty
                ? const Center(
                    child: Text('NENHUM AGENTE ENCONTRADO',
                        style: TextStyle(color: Colors.grey, fontSize: 12)))
                : ListView.separated(
                    itemCount: filteredMembers.length,
                    separatorBuilder: (ctx, i) =>
                        const Divider(height: 1, indent: 70),
                    itemBuilder: (ctx, i) {
                      final m = filteredMembers[i];
                      final id = m['id'] as int;
                      final isSelected = _selectedIds.contains(id);

                      return CheckboxListTile(
                        value: isSelected,
                        activeColor: widget.confirmColor,
                        onChanged: (val) {
                          setState(() {
                            if (val == true) {
                              _selectedIds.add(id);
                            } else {
                              _selectedIds.remove(id);
                            }
                          });
                        },
                        secondary: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.person_outline),
                        ),
                        title: Text(
                          (m['user_display'] ?? 'Usuário')
                              .toString()
                              .toUpperCase(),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        controlAffinity: ListTileControlAffinity.trailing,
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _selectedIds.isEmpty
                    ? null
                    : () => widget.onConfirm(_selectedIds.toList()),
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.confirmColor,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  '${widget.confirmLabel} ${_selectedIds.length} SELECIONADO(S)',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, letterSpacing: 1.1),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
