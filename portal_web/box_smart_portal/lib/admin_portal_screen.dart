import 'dart:convert';
import 'package:box_smart_portal/relatorio_curva_abc_tab.dart';
import 'package:box_smart_portal/relatorio_recorrencia_tab.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_dashboard_screen.dart';
import 'admin_pedidos_screen.dart';
import 'admin_frete_screen.dart';
import 'configuracoes_appbar_screen.dart';
import 'fila_pedidos_separador_screen.dart';
import 'gerenciar_produtos_tab.dart';
import 'gerenciar_categorias_tab.dart';
import 'gerenciar_subcategorias_tab.dart';
import 'gerenciar_banners_tab.dart';
import 'gerenciar_secoes_tab.dart';
import 'gerenciar_encarte_tab.dart';
import 'box_prime_admin_screen.dart';
import 'gerenciar_notificacoes_tab.dart';
import 'entregador_screen.dart';
import 'gerenciar_usuarios_tab.dart';
import 'login_admin_screen.dart';
import 'relatorio_vendas_bairro_tab.dart';
import 'gerenciar_cupons_tab.dart';

class MenuItemPortal {
  final String label;
  final String grupo;
  final IconData icon;
  final IconData selectedIcon;
  final Widget tela;
  final List<String> perfisPermitidos;

  MenuItemPortal({
    required this.label,
    required this.grupo,
    required this.icon,
    required this.selectedIcon,
    required this.tela,
    required this.perfisPermitidos,
  });
}

class AdminPortalScreen extends StatefulWidget {
  final String token;
  final String baseUrl;
  final String nomeUsuario;

  const AdminPortalScreen({
    super.key,
    required this.token,
    required this.baseUrl,
    this.nomeUsuario = 'Gestor',
  });

  @override
  State<AdminPortalScreen> createState() => _AdminPortalScreenState();
}

class _AdminPortalScreenState extends State<AdminPortalScreen> {
  int _indiceSelecionado = 0;
  List<MenuItemPortal> _menuFiltrado = [];
  bool _carregandoSessao = true;

  String _nomeGestor = 'Gestor';
  String _cargoGestor = 'admin';
  String _iniciais = 'BS';

  @override
  void initState() {
    super.initState();
    _carregarDadosERegistrarMenus();
  }

  /// Decodifica o payload do JWT para recuperar nome/perfil mesmo se o SharedPreferences
  /// tiver sido limpo ou perdido após inatividade no navegador.
  Map<String, dynamic> _decodificarJwt(String token) {
    try {
      final partes = token.split('.');
      if (partes.length != 3) return {};
      String payload = partes[1].replaceAll('-', '+').replaceAll('_', '/');
      switch (payload.length % 4) {
        case 2:
          payload += '==';
          break;
        case 3:
          payload += '=';
          break;
      }
      final decoded = utf8.decode(base64Decode(payload));
      final map = jsonDecode(decoded);
      if (map is Map<String, dynamic>) return map;
    } catch (_) {}
    return {};
  }

  Future<void> _carregarDadosERegistrarMenus() async {
    final prefs = await SharedPreferences.getInstance();
    final jwtData = _decodificarJwt(widget.token);

    // 1. Recupera o nome com prioridade: SharedPreferences -> widget -> JWT -> fallback
    String nomeSalvo = (prefs.getString('user_nome') ??
        prefs.getString('nome') ??
        '')
        .trim();
    if (nomeSalvo.isEmpty || nomeSalvo == 'Usuário Operacional') {
      final nomeJwt = (jwtData['nome'] ?? jwtData['name'] ?? '').toString().trim();
      if (nomeJwt.isNotEmpty) {
        nomeSalvo = nomeJwt;
      } else if (widget.nomeUsuario.trim().isNotEmpty &&
          widget.nomeUsuario != 'Gestor') {
        nomeSalvo = widget.nomeUsuario.trim();
      } else {
        nomeSalvo = 'Administrador';
      }
    }

    // 2. Recupera o cargo/perfil com fallback seguro via JWT para nunca rebaixar um Admin
    String cargoSalvo = (prefs.getString('user_perfil') ??
        prefs.getString('perfil') ??
        prefs.getString('cargo') ??
        '')
        .trim()
        .toLowerCase();

    if (cargoSalvo.isEmpty) {
      final cargoJwt = (jwtData['perfil'] ??
          jwtData['role'] ??
          jwtData['cargo'] ??
          jwtData['tipo'] ??
          '')
          .toString()
          .trim()
          .toLowerCase();
      if (cargoJwt.isNotEmpty) {
        cargoSalvo = cargoJwt;
      } else if (jwtData['is_admin'] == true) {
        cargoSalvo = 'admin';
      } else {
        // Se entrou no AdminPortalScreen com token válido e sem restrição explícita
        cargoSalvo = 'admin';
      }
    }

    // Regrava no SharedPreferences para garantir persistência nas próximas recargas
    await prefs.setString('user_nome', nomeSalvo);
    await prefs.setString('user_perfil', cargoSalvo);
    if (widget.token.isNotEmpty) {
      await prefs.setString('token', widget.token);
    }

    final todosOsMenus = [
      // GRUPO: OPERAÇÃO
      MenuItemPortal(
        label: 'Métricas',
        grupo: 'OPERAÇÃO',
        icon: Icons.analytics_outlined,
        selectedIcon: Icons.analytics_rounded,
        tela: AdminDashboardScreen(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Pedidos',
        grupo: 'OPERAÇÃO',
        icon: Icons.receipt_long_outlined,
        selectedIcon: Icons.receipt_long_rounded,
        tela: AdminPedidosScreen(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Separação',
        grupo: 'OPERAÇÃO',
        icon: Icons.inventory_outlined,
        selectedIcon: Icons.inventory_rounded,
        tela: FilaPedidosSeparadorScreen(
          baseUrl: widget.baseUrl,
          token: widget.token,
          nomeSeparador: nomeSalvo,
          dentroDoPortal: true,
        ),
        perfisPermitidos: ['admin', 'gestor', 'separador'],
      ),
      MenuItemPortal(
        label: 'Entregas',
        grupo: 'OPERAÇÃO',
        icon: Icons.delivery_dining_outlined,
        selectedIcon: Icons.delivery_dining_rounded,
        tela: EntregadorScreen(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor', 'entregador'],
      ),
      MenuItemPortal(
        label: 'Taxa & Frete',
        grupo: 'OPERAÇÃO',
        icon: Icons.local_shipping_outlined,
        selectedIcon: Icons.local_shipping_rounded,
        tela: AdminFreteScreen(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),

      // GRUPO: CATÁLOGO & VITRINE
      MenuItemPortal(
        label: 'Produtos',
        grupo: 'CATÁLOGO & VITRINE',
        icon: Icons.inventory_2_outlined,
        selectedIcon: Icons.inventory_2_rounded,
        tela: GerenciarProdutosTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Categorias',
        grupo: 'CATÁLOGO & VITRINE',
        icon: Icons.category_outlined,
        selectedIcon: Icons.category_rounded,
        tela: GerenciarCategoriasTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Subcategorias',
        grupo: 'CATÁLOGO & VITRINE',
        icon: Icons.subdirectory_arrow_right_rounded,
        selectedIcon: Icons.subdirectory_arrow_right_rounded,
        tela: GerenciarSubcategoriasTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Banners',
        grupo: 'CATÁLOGO & VITRINE',
        icon: Icons.view_carousel_outlined,
        selectedIcon: Icons.view_carousel_rounded,
        tela: GerenciarBannersTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Seções',
        grupo: 'CATÁLOGO & VITRINE',
        icon: Icons.dashboard_customize_outlined,
        selectedIcon: Icons.dashboard_customize_rounded,
        tela: GerenciarSecoesTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Jornal',
        grupo: 'CATÁLOGO & VITRINE',
        icon: Icons.newspaper_outlined,
        selectedIcon: Icons.newspaper_rounded,
        tela: GerenciarEncarteTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Visual App',
        grupo: 'CATÁLOGO & VITRINE',
        icon: Icons.palette_outlined,
        selectedIcon: Icons.palette_rounded,
        tela: ConfiguracoesAppBarScreen(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),

      // GRUPO: MARKETING & FIDELIDADE
      MenuItemPortal(
        label: 'Cupons',
        grupo: 'MARKETING',
        icon: Icons.local_offer_outlined,
        selectedIcon: Icons.local_offer_rounded,
        tela: GerenciarCuponsTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Campanhas',
        grupo: 'MARKETING',
        icon: Icons.campaign_outlined,
        selectedIcon: Icons.campaign_rounded,
        tela: GerenciarNotificacoesTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Box Prime',
        grupo: 'MARKETING',
        icon: Icons.workspace_premium_outlined,
        selectedIcon: Icons.workspace_premium_rounded,
        tela: BoxPrimeAdminScreen(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),

      // GRUPO: INTELIGÊNCIA & EQUIPE
      MenuItemPortal(
        label: 'Vendas p/ Bairro',
        grupo: 'RELATÓRIOS & EQUIPE',
        icon: Icons.map_outlined,
        selectedIcon: Icons.map_rounded,
        tela: RelatorioVendasBairroTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Retenção',
        grupo: 'RELATÓRIOS & EQUIPE',
        icon: Icons.repeat_rounded,
        selectedIcon: Icons.repeat_on_rounded,
        tela: RelatorioRecorrenciaTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Curva ABC',
        grupo: 'RELATÓRIOS & EQUIPE',
        icon: Icons.pie_chart_outline_rounded,
        selectedIcon: Icons.pie_chart_rounded,
        tela: RelatorioCurvaAbcTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
      MenuItemPortal(
        label: 'Perfis & Acesso',
        grupo: 'RELATÓRIOS & EQUIPE',
        icon: Icons.admin_panel_settings_outlined,
        selectedIcon: Icons.admin_panel_settings_rounded,
        tela: GerenciarUsuariosTab(baseUrl: widget.baseUrl, token: widget.token),
        perfisPermitidos: ['admin', 'gestor'],
      ),
    ];

    final menuFiltrado = todosOsMenus.where((item) {
      if (cargoSalvo == 'admin' || cargoSalvo == 'gestor') return true;
      return item.perfisPermitidos.contains(cargoSalvo);
    }).toList();

    String iniciais = 'BS';
    if (nomeSalvo.isNotEmpty) {
      final partes = nomeSalvo.trim().split(RegExp(r'\s+'));
      if (partes.length > 1) {
        iniciais = '${partes[0][0]}${partes[1][0]}'.toUpperCase();
      } else if (partes.isNotEmpty) {
        iniciais = partes[0].substring(0, partes[0].length >= 2 ? 2 : 1).toUpperCase();
      }
    }

    // Restaura a última aba aberta caso o navegador tenha recarregado após inatividade
    final ultimoIndice = prefs.getInt('portal_ultimo_indice') ?? 0;
    final indiceSeguro =
    (ultimoIndice >= 0 && ultimoIndice < menuFiltrado.length) ? ultimoIndice : 0;

    if (!mounted) return;
    setState(() {
      _nomeGestor = nomeSalvo;
      _cargoGestor = cargoSalvo;
      _iniciais = iniciais;
      _menuFiltrado = menuFiltrado;
      _indiceSelecionado = indiceSeguro;
      _carregandoSessao = false;
    });
  }

  Future<void> _selecionarMenu(int index, bool isMobile) async {
    setState(() => _indiceSelecionado = index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('portal_ultimo_indice', index);
    if (isMobile && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _fazerLogout() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Colors.redAccent),
            SizedBox(width: 10),
            Text('Sair do Sistema', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text('Deseja realmente encerrar sua sessão no painel?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sair', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => LoginAdminScreen(baseUrl: widget.baseUrl),
        ),
            (route) => false,
      );
    }
  }

  Color _corBadgeCargo(String cargo) {
    switch (cargo) {
      case 'admin':
      case 'gestor':
        return const Color(0xFF2563EB);
      case 'separador':
        return const Color(0xFFD97706);
      case 'entregador':
        return const Color(0xFF059669);
      default:
        return const Color(0xFF475569);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_carregandoSessao || _menuFiltrado.isEmpty) {
      return const Scaffold(
        backgroundColor: Color(0xFFF8FAFC),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
        ),
      );
    }

    final itemAtivo = _menuFiltrado[_indiceSelecionado];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 900;

        final topBar = Container(
          height: 68,
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          child: Row(
            children: [
              if (isMobile)
                Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.menu_rounded, color: Color(0xFF0F172A)),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                  ),
                ),
              // Breadcrumb e Título dinâmico da tela atual
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  itemAtivo.selectedIcon,
                  color: const Color(0xFF1D4ED8),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isMobile)
                      Text(
                        itemAtivo.grupo,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    Text(
                      itemAtivo.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.3,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Pill do Usuário Logado + Cargo
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: _corBadgeCargo(_cargoGestor),
                      child: Text(
                        _iniciais,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (!isMobile) ...[
                      const SizedBox(width: 10),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nomeGestor,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: _corBadgeCargo(_cargoGestor).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _cargoGestor.toUpperCase(),
                              style: TextStyle(
                                fontSize: 9,
                                color: _corBadgeCargo(_cargoGestor),
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Encerrar Sessão',
                child: InkWell(
                  onTap: _fazerLogout,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: const Icon(
                      Icons.logout_rounded,
                      color: Color(0xFFDC2626),
                      size: 19,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        Widget buildMenuLateral() {
          String? grupoAtual;
          final List<Widget> itensSidebar = [];

          for (int i = 0; i < _menuFiltrado.length; i++) {
            final item = _menuFiltrado[i];
            final selecionado = i == _indiceSelecionado;

            if (item.grupo != grupoAtual) {
              grupoAtual = item.grupo;
              itensSidebar.add(
                Padding(
                  padding: EdgeInsets.fromLTRB(16, i == 0 ? 8 : 18, 16, 6),
                  child: Text(
                    grupoAtual,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
              );
            }

            itensSidebar.add(
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _selecionarMenu(i, isMobile),
                    borderRadius: BorderRadius.circular(10),
                    hoverColor: const Color(0xFF1E293B),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: selecionado
                            ? const Color(0xFF2563EB).withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selecionado
                              ? const Color(0xFF3B82F6).withValues(alpha: 0.45)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selecionado ? item.selectedIcon : item.icon,
                            size: 20,
                            color: selecionado
                                ? const Color(0xFF60A5FA)
                                : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.label,
                              style: TextStyle(
                                color: selecionado
                                    ? Colors.white
                                    : const Color(0xFFCBD5E1),
                                fontWeight: selecionado
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 13.5,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (selecionado)
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFF60A5FA),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Container(
            width: 245,
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
              border: Border(right: BorderSide(color: Color(0xFF1E293B))),
            ),
            child: Column(
              children: [
                // Cabeçalho da Marca
                Container(
                  height: 68,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Color(0xFF1E293B))),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BOX SMART',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            'Management Portal',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Lista de Menus por Categoria
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    children: itensSidebar,
                  ),
                ),
              ],
            ),
          );
        }

        Widget buildConteudoAtivo() {
          return Container(
            margin: EdgeInsets.all(isMobile ? 0 : 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: itemAtivo.tela,
            ),
          );
        }

        if (isMobile) {
          return Scaffold(
            backgroundColor: const Color(0xFFF1F5F9),
            drawer: Drawer(
              backgroundColor: const Color(0xFF0F172A),
              child: buildMenuLateral(),
            ),
            body: SafeArea(
              child: Column(
                children: [
                  topBar,
                  Expanded(child: buildConteudoAtivo()),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF1F5F9),
          body: Row(
            children: [
              buildMenuLateral(),
              Expanded(
                child: Column(
                  children: [
                    topBar,
                    Expanded(child: buildConteudoAtivo()),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}