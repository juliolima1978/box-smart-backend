import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'detalhes_pedido_gestor_screen.dart';

class AdminPedidosScreen extends StatefulWidget {
  final String baseUrl;
  final String token;

  const AdminPedidosScreen({
    super.key,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<AdminPedidosScreen> createState() => _AdminPedidosScreenState();
}

class _AdminPedidosScreenState extends State<AdminPedidosScreen> {
  bool _isLoading = true;
  List<dynamic> _pedidos = [];
  String _filtroStatus = 'TODOS';

  final TextEditingController _buscaController = TextEditingController();
  String _termoBusca = '';

  final NumberFormat _formatoMoeda = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
  );

  @override
  void initState() {
    super.initState();
    _carregarPedidos();
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  String _formatarStatus(String? status) {
    if (status == null || status.isEmpty) return 'Pendente';
    final s = status.toUpperCase().replaceAll(' ', '_');
    if (s == 'CONCLUIDO' || s == 'ENTREGUE') return 'Concluído';
    if (s == 'SAIU_PARA_ENTREGA' || s == 'EM_ROTA') return 'Saiu p/ Entrega';
    if (s == 'EM_SEPARACAO') return 'Em Separação';
    if (s == 'SEPARADO') return 'Separado';
    if (s == 'PENDENTE') return 'Pendente';
    if (s == 'CANCELADO') return 'Cancelado';

    return status
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map((palavra) => palavra.isNotEmpty
        ? '${palavra[0].toUpperCase()}${palavra.substring(1)}'
        : '')
        .join(' ');
  }

  String _formatarDataHora(String? isoStr) {
    if (isoStr == null || isoStr.isEmpty) return '';
    try {
      final dt = DateTime.parse(isoStr).toLocal();
      return DateFormat('dd/MM/yyyy • HH:mm').format(dt);
    } catch (_) {
      return '';
    }
  }

  Color _obterCorStatus(String? status) {
    final s = status?.toUpperCase().replaceAll(' ', '_') ?? '';
    switch (s) {
      case 'PENDENTE':
        return const Color(0xFFD97706);
      case 'EM_SEPARACAO':
      case 'APROVADO':
        return const Color(0xFF2563EB);
      case 'SEPARADO':
        return const Color(0xFF7C3AED);
      case 'SAIU_PARA_ENTREGA':
      case 'EM_ROTA':
        return const Color(0xFF0284C7);
      case 'CONCLUIDO':
      case 'ENTREGUE':
        return const Color(0xFF059669);
      case 'CANCELADO':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF64748B);
    }
  }

  Color _obterBgCorStatus(String? status) {
    final s = status?.toUpperCase().replaceAll(' ', '_') ?? '';
    switch (s) {
      case 'PENDENTE':
        return const Color(0xFFFEF3C7);
      case 'EM_SEPARACAO':
      case 'APROVADO':
        return const Color(0xFFEFF6FF);
      case 'SEPARADO':
        return const Color(0xFFF5F3FF);
      case 'SAIU_PARA_ENTREGA':
      case 'EM_ROTA':
        return const Color(0xFFE0F2FE);
      case 'CONCLUIDO':
      case 'ENTREGUE':
        return const Color(0xFFECFDF5);
      case 'CANCELADO':
        return const Color(0xFFFEF2F2);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  Future<void> _carregarPedidos() async {
    setState(() => _isLoading = true);
    try {
      String url = '${widget.baseUrl}/admin/pedidos';
      if (_filtroStatus != 'TODOS') {
        url += '?status=$_filtroStatus';
      }

      final response = await http.get(
        Uri.parse(url),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          _pedidos = jsonDecode(response.body) ?? [];
          _isLoading = false;
        });
      } else {
        _mostrarErro('Erro ao carregar pedidos.');
      }
    } catch (e) {
      _mostrarErro('Erro de conexão: $e');
    }
  }

  Future<void> _atualizarStatus(int pedidoId, String novoStatus) async {
    try {
      final response = await http.patch(
        Uri.parse('${widget.baseUrl}/admin/pedidos/$pedidoId/status'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'status': novoStatus}),
      );

      if (response.statusCode == 200) {
        if (!mounted) return;
        _mostrarSucesso('Status do Pedido #$pedidoId atualizado!');
        _carregarPedidos();
      } else {
        _mostrarErro('Não foi possível atualizar o status.');
      }
    } catch (e) {
      _mostrarErro('Erro de conexão: $e');
    }
  }

  void _abrirDetalhesGestor(Map<String, dynamic> pedido) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetalhesPedidoGestorScreen(
          pedido: pedido,
          baseUrl: widget.baseUrl,
          token: widget.token,
        ),
      ),
    );
    _carregarPedidos();
  }

  void _mostrarErro(String msg) {
    if (!mounted) return;
    setState(() => _isLoading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _mostrarSucesso(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // --- Indicadores para Cards KPIs ---
  int get _totalPedidos => _pedidos.length;
  int get _totalPendentes => _pedidos
      .where((p) =>
  (p['status'] ?? '').toString().toUpperCase().replaceAll(' ', '_') ==
      'PENDENTE')
      .length;
  int get _totalEmSeparacao => _pedidos.where((p) {
    final s =
    (p['status'] ?? '').toString().toUpperCase().replaceAll(' ', '_');
    return s == 'EM_SEPARACAO' || s == 'SEPARADO';
  }).length;
  double get _faturamentoTotal {
    double total = 0.0;
    for (var p in _pedidos) {
      final rawStatus =
      (p['status'] ?? '').toString().toUpperCase().replaceAll(' ', '_');
      if (rawStatus != 'CANCELADO') {
        total += double.tryParse(p['total']?.toString() ?? '0') ?? 0.0;
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final opcoesFiltro = [
      {'label': 'Todos', 'value': 'TODOS'},
      {'label': 'Pendentes', 'value': 'PENDENTE'},
      {'label': 'Em Separação', 'value': 'EM_SEPARACAO'},
      {'label': 'Saiu p/ Entrega', 'value': 'SAIU_PARA_ENTREGA'},
      {'label': 'Concluídos', 'value': 'CONCLUIDO'},
      {'label': 'Cancelados', 'value': 'CANCELADO'},
    ];

    final pedidosFiltrados = _pedidos.where((p) {
      if (_termoBusca.isEmpty) return true;
      final termo = _termoBusca.toLowerCase();
      final idStr = p['id'].toString();
      String clienteNome = '';
      if (p['cliente_nome'] != null && p['cliente_nome'].toString().isNotEmpty) {
        clienteNome = p['cliente_nome'].toString().toLowerCase();
      } else if (p['cliente'] is Map) {
        clienteNome = (p['cliente']['nome'] ?? '').toString().toLowerCase();
      }
      final pagamento = (p['forma_pagamento'] ?? '').toString().toLowerCase();
      return idStr.contains(termo) ||
          clienteNome.contains(termo) ||
          pagamento.contains(termo);
    }).toList();

    final bool isMobileLayout = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // CABEÇALHO INTERNO
          Container(
            padding: EdgeInsets.fromLTRB(
              isMobileLayout ? 12 : 24,
              isMobileLayout ? 10 : 16,
              isMobileLayout ? 12 : 24,
              isMobileLayout ? 10 : 16,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Gerenciamento de Pedidos',
                            style: TextStyle(
                              color: const Color(0xFF0F172A),
                              fontWeight: FontWeight.w800,
                              fontSize: isMobileLayout ? 16 : 18,
                              letterSpacing: -0.3,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Text(
                              '${pedidosFiltrados.length} exibidos',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Acompanhe o status, valores e detalhes operacionais de cada venda.',
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Atualizar lista',
                  child: InkWell(
                    onTap: _isLoading ? null : _carregarPedidos,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 38,
                      width: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Icon(
                        Icons.refresh_rounded,
                        color: Color(0xFF334155),
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // CORPO ROLÁVEL
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isMobileLayout ? 10.0 : 20.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1360),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. CARDS KPIs
                      _buildKpiGrid(),
                      SizedBox(height: isMobileLayout ? 12 : 18),

                      // 2. BARRA DE BUSCA E FILTROS
                      Container(
                        padding: EdgeInsets.all(isMobileLayout ? 10 : 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isCompact = constraints.maxWidth < 920;

                            final campoBusca = SizedBox(
                              height: 42,
                              child: TextField(
                                controller: _buscaController,
                                style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                                decoration: InputDecoration(
                                  hintText: 'Buscar por #ID, cliente ou pagamento...',
                                  hintStyle: const TextStyle(
                                      color: Color(0xFF94A3B8), fontSize: 13),
                                  prefixIcon: const Icon(Icons.search_rounded,
                                      color: Color(0xFF64748B), size: 20),
                                  suffixIcon: _termoBusca.isNotEmpty
                                      ? IconButton(
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18, color: Color(0xFF64748B)),
                                    onPressed: () {
                                      _buscaController.clear();
                                      setState(() => _termoBusca = '');
                                    },
                                  )
                                      : null,
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide:
                                    const BorderSide(color: Color(0xFFE2E8F0)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                        color: Color(0xFF2563EB), width: 1.5),
                                  ),
                                ),
                                onChanged: (valor) {
                                  setState(() => _termoBusca = valor.trim());
                                },
                              ),
                            );

                            final pillsFiltro = Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: opcoesFiltro.map((opcao) {
                                    final bool ativo = _filtroStatus == opcao['value'];
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 1),
                                      child: InkWell(
                                        onTap: () {
                                          if (!ativo) {
                                            setState(() {
                                              _filtroStatus = opcao['value']!;
                                            });
                                            _carregarPedidos();
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(8),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 160),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: ativo
                                                ? Colors.white
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(8),
                                            boxShadow: ativo
                                                ? [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withValues(alpha: 0.05),
                                                blurRadius: 4,
                                                offset: const Offset(0, 1),
                                              ),
                                            ]
                                                : null,
                                          ),
                                          child: Text(
                                            opcao['label']!,
                                            style: TextStyle(
                                              color: ativo
                                                  ? const Color(0xFF0F172A)
                                                  : const Color(0xFF64748B),
                                              fontWeight: ativo
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            );

                            if (isCompact) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  campoBusca,
                                  const SizedBox(height: 12),
                                  pillsFiltro,
                                ],
                              );
                            }

                            return Row(
                              children: [
                                Expanded(flex: 3, child: campoBusca),
                                const SizedBox(width: 16),
                                Flexible(flex: 5, child: pillsFiltro),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 3. TABELA / LISTAGEM DE PEDIDOS
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.025),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: _isLoading
                            ? const Padding(
                          padding: EdgeInsets.all(48.0),
                          child: Center(
                            child: CircularProgressIndicator(
                                color: Color(0xFF2563EB)),
                          ),
                        )
                            : pedidosFiltrados.isEmpty
                            ? Padding(
                          padding: const EdgeInsets.all(48.0),
                          child: Center(
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.receipt_long_outlined,
                                    size: 36,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Nenhum pedido encontrado com os filtros atuais.',
                                  style: TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                            : LayoutBuilder(
                          builder: (context, constraints) {
                            final isDesktop = constraints.maxWidth >= 780;

                            return Column(
                              children: [
                                if (isDesktop)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20, vertical: 12),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(16)),
                                      border: Border(
                                        bottom: BorderSide(
                                            color: Color(0xFFE2E8F0)),
                                      ),
                                    ),
                                    child: const Row(
                                      children: [
                                        SizedBox(
                                          width: 145,
                                          child: Text(
                                            'PEDIDO',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF64748B),
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            'CLIENTE & PAGAMENTO',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF64748B),
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 145,
                                          child: Text(
                                            'STATUS',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF64748B),
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 120,
                                          child: Text(
                                            'TOTAL',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF64748B),
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 130,
                                          child: Text(
                                            'AÇÕES',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF64748B),
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ListView.separated(
                                  shrinkWrap: true,
                                  physics:
                                  const NeverScrollableScrollPhysics(),
                                  itemCount: pedidosFiltrados.length,
                                  separatorBuilder: (context, index) =>
                                  const Divider(
                                      height: 1,
                                      color: Color(0xFFF1F5F9)),
                                  itemBuilder: (context, index) {
                                    final pedido =
                                    Map<String, dynamic>.from(
                                        pedidosFiltrados[index]
                                        as Map);
                                    return isDesktop
                                        ? _buildLinhaDesktop(pedido)
                                        : _buildLinhaMobile(pedido);
                                  },
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinhaDesktop(Map<String, dynamic> pedido) {
    final rawStatus = (pedido['status'] ?? 'PENDENTE').toString();
    final totalPedido = double.tryParse(pedido['total']?.toString() ?? '0') ?? 0.0;
    final dataHora = _formatarDataHora(pedido['data_criacao']?.toString());
    final formaPagamento = (pedido['forma_pagamento'] ?? '').toString();
    final List<dynamic> itens = (pedido['itens'] as List<dynamic>?) ?? [];

    String nomeCliente = 'Cliente ID: ${pedido['cliente_id']}';
    if (pedido['cliente_nome'] != null &&
        pedido['cliente_nome'].toString().isNotEmpty) {
      nomeCliente = pedido['cliente_nome'].toString();
    } else if (pedido['cliente'] is Map) {
      nomeCliente = pedido['cliente']['nome'] ??
          pedido['cliente']['razao_social'] ??
          nomeCliente;
    }

    final Color corTexto = _obterCorStatus(rawStatus);
    final Color corFundo = _obterBgCorStatus(rawStatus);

    return InkWell(
      onTap: () => _abrirDetalhesGestor(pedido),
      hoverColor: const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            // Coluna 1: #Pedido + Data
            SizedBox(
              width: 145,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '#${pedido['id']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${itens.length} ${itens.length == 1 ? 'item' : 'itens'}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  if (dataHora.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      dataHora,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Coluna 2: Cliente + Pagamento
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nomeCliente,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (formaPagamento.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.credit_card_rounded,
                              size: 13, color: Color(0xFF64748B)),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              formaPagamento,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Coluna 3: Status Badge
            SizedBox(
              width: 145,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: corFundo,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: corTexto.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    _formatarStatus(rawStatus),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: corTexto,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),

            // Coluna 4: Valor Total
            SizedBox(
              width: 120,
              child: Text(
                _formatoMoeda.format(totalPedido),
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),

            // Coluna 5: Ações
            SizedBox(
              width: 130,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => _abrirDetalhesGestor(pedido),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1D4ED8),
                      side: const BorderSide(color: Color(0xFFBFDBFE)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      minimumSize: const Size(0, 32),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text(
                      'Detalhes',
                      style:
                      TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _buildMenuAcoesPedido(pedido),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinhaMobile(Map<String, dynamic> pedido) {
    final rawStatus = (pedido['status'] ?? 'PENDENTE').toString();
    final totalPedido = double.tryParse(pedido['total']?.toString() ?? '0') ?? 0.0;

    String nomeCliente = 'Cliente ID: ${pedido['cliente_id']}';
    if (pedido['cliente_nome'] != null &&
        pedido['cliente_nome'].toString().isNotEmpty) {
      nomeCliente = pedido['cliente_nome'].toString();
    } else if (pedido['cliente'] is Map) {
      nomeCliente = pedido['cliente']['nome'] ??
          pedido['cliente']['razao_social'] ??
          nomeCliente;
    }

    final Color corTexto = _obterCorStatus(rawStatus);
    final Color corFundo = _obterBgCorStatus(rawStatus);

    return InkWell(
      onTap: () => _abrirDetalhesGestor(pedido),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: corFundo,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: corTexto.withValues(alpha: 0.3)),
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                color: corTexto,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pedido #${pedido['id']}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    nomeCliente,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: corFundo,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: corTexto.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          _formatarStatus(rawStatus),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: corTexto,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                      Text(
                        _formatoMoeda.format(totalPedido),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            _buildMenuAcoesPedido(pedido),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuAcoesPedido(Map<String, dynamic> pedido) {
    return PopupMenuButton<String>(
      tooltip: 'Alterar status',
      icon: const Icon(Icons.more_vert_rounded,
          color: Color(0xFF64748B), size: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (valor) {
        if (valor == 'detalhes') {
          _abrirDetalhesGestor(pedido);
        } else {
          _atualizarStatus(pedido['id'], valor);
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'detalhes',
          child: Row(
            children: [
              Icon(Icons.visibility_outlined,
                  size: 16, color: Color(0xFF2563EB)),
              SizedBox(width: 8),
              Text('Ver Detalhes', style: TextStyle(fontSize: 12.5)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
            value: 'PENDENTE',
            child: Text('Mudar para Pendente', style: TextStyle(fontSize: 12.5))),
        const PopupMenuItem(
            value: 'EM_SEPARACAO',
            child:
            Text('Mudar para Em Separação', style: TextStyle(fontSize: 12.5))),
        const PopupMenuItem(
            value: 'SAIU_PARA_ENTREGA',
            child: Text('Mudar para Saiu p/ Entrega',
                style: TextStyle(fontSize: 12.5))),
        const PopupMenuItem(
            value: 'CONCLUIDO',
            child:
            Text('Mudar para Concluído', style: TextStyle(fontSize: 12.5))),
        const PopupMenuItem(
            value: 'CANCELADO',
            child:
            Text('Mudar para Cancelado', style: TextStyle(fontSize: 12.5))),
      ],
    );
  }

  Widget _buildKpiGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isPequeno = constraints.maxWidth < 920;
        final cards = [
          _buildKpiCard(
            'Total de Pedidos',
            '$_totalPedidos',
            'Pedidos listados no filtro',
            Icons.receipt_long_rounded,
            const Color(0xFF2563EB),
            const Color(0xFFEFF6FF),
          ),
          _buildKpiCard(
            'Pendentes',
            '$_totalPendentes',
            'Aguardando início',
            Icons.hourglass_top_rounded,
            const Color(0xFFD97706),
            const Color(0xFFFEF3C7),
          ),
          _buildKpiCard(
            'Em Separação',
            '$_totalEmSeparacao',
            'Sendo preparados na loja',
            Icons.inventory_2_rounded,
            const Color(0xFF7C3AED),
            const Color(0xFFF5F3FF),
          ),
          _buildKpiCard(
            'Faturamento Ativo',
            _formatoMoeda.format(_faturamentoTotal),
            'Excluindo pedidos cancelados',
            Icons.account_balance_wallet_rounded,
            const Color(0xFF059669),
            const Color(0xFFECFDF5),
          ),
        ];

        if (isPequeno) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[3]),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 14),
            Expanded(child: cards[1]),
            const SizedBox(width: 14),
            Expanded(child: cards[2]),
            const SizedBox(width: 14),
            Expanded(child: cards[3]),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(
      String title,
      String value,
      String subtitle,
      IconData icon,
      Color color,
      Color bgColor,
      ) {
    return Container(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 12 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}