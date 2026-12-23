import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

class AdminDashboardScreen extends StatefulWidget {
  final String baseUrl;
  final String token;

  const AdminDashboardScreen({
    super.key,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _isLoading = true;
  bool _isGerandoIA = false;
  String _insightIA =
      'Analisando o fluxo recente e as tendências do setor supermercadista para gerar recomendações estratégicas...';

  String _filtroPeriodo = 'todos'; // 'hoje', '7dias', 'este_mes', 'todos'

  // Variáveis dos Relatórios Tradicionais
  Map<String, dynamic> _dadosResumo = {};
  List<dynamic> _produtosMaisVendidos = [];
  List<dynamic> _ticketMedioDiario = [];
  Map<String, dynamic> _dadosConversao = {};
  List<dynamic> _produtosEstoqueCritico = [];
  Map<String, dynamic> _desempenhoClube = {};
  List<dynamic> _faturamentoCategoria = [];

  // Variáveis de BI & IA Avançadas
  Map<String, dynamic> _dadosLeadTime = {};
  Map<String, dynamic> _dadosChurn = {};
  List<dynamic> _dadosPrevisaoDemanda = [];
  Map<String, dynamic> _dadosVendasAcumuladas = {};

  final Color _corPrimaria = const Color(0xFF2563EB);
  final Color _corDarkSlate = const Color(0xFF0F172A);

  final NumberFormat _formatoMoeda = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
  );

  @override
  void initState() {
    super.initState();
    _carregarResumo();
  }

  Map<String, String> _obterParamsData() {
    final agora = DateTime.now();
    final formatoData = DateFormat('yyyy-MM-dd');

    switch (_filtroPeriodo) {
      case 'hoje':
        final hojeStr = formatoData.format(agora);
        return {'data_inicio': hojeStr, 'data_fim': hojeStr};
      case '7dias':
        final seteDiasAtras = agora.subtract(const Duration(days: 7));
        return {
          'data_inicio': formatoData.format(seteDiasAtras),
          'data_fim': formatoData.format(agora),
        };
      case 'este_mes':
        final primeiroDiaMes = DateTime(agora.year, agora.month, 1);
        return {
          'data_inicio': formatoData.format(primeiroDiaMes),
          'data_fim': formatoData.format(agora),
        };
      default:
        return {};
    }
  }

  Uri _montarUri(String rota) {
    final base = Uri.parse('${widget.baseUrl}$rota');
    final params = _obterParamsData();
    if (params.isEmpty) return base;
    return base.replace(queryParameters: params);
  }

  Future<void> _carregarResumo() async {
    setState(() => _isLoading = true);
    try {
      final headers = {'Authorization': 'Bearer ${widget.token}'};

      // Dispara todas as consultas em paralelo para carregamento rápido
      final responses = await Future.wait([
        http.get(_montarUri('/admin/relatorios/resumo'), headers: headers),
        http.get(_montarUri('/admin/relatorios/produtos-mais-vendidos'), headers: headers),
        http.get(_montarUri('/admin/relatorios/ticket-medio-diario'), headers: headers),
        http.get(_montarUri('/admin/relatorios/taxa-conversao'), headers: headers),
        http.get(_montarUri('/admin/relatorios/estoque-critico'), headers: headers),
        http.get(_montarUri('/admin/relatorios/desempenho-clube'), headers: headers),
        http.get(_montarUri('/admin/relatorios/faturamento-categoria'), headers: headers),
        http.get(_montarUri('/admin/relatorios/lead-time'), headers: headers),
        http.get(_montarUri('/admin/relatorios/risco-churn'), headers: headers),
        http.get(_montarUri('/admin/relatorios/previsao-demanda'), headers: headers),
        http.get(_montarUri('/admin/relatorios/vendas-acumuladas'), headers: headers),
      ]);

      if (!mounted) return;

      if (responses[0].statusCode == 200) {
        setState(() {
          _dadosResumo = jsonDecode(responses[0].body) ?? {};
          _produtosMaisVendidos = responses[1].statusCode == 200 ? (jsonDecode(responses[1].body) ?? []) : [];
          _ticketMedioDiario = responses[2].statusCode == 200 ? (jsonDecode(responses[2].body) ?? []) : [];
          _dadosConversao = responses[3].statusCode == 200 ? (jsonDecode(responses[3].body) ?? {}) : {};
          _produtosEstoqueCritico = responses[4].statusCode == 200 ? (jsonDecode(responses[4].body) ?? []) : [];
          _desempenhoClube = responses[5].statusCode == 200 ? (jsonDecode(responses[5].body) ?? {}) : {};
          _faturamentoCategoria = responses[6].statusCode == 200 ? (jsonDecode(responses[6].body) ?? []) : [];
          _dadosLeadTime = responses[7].statusCode == 200 ? (jsonDecode(responses[7].body) ?? {}) : {};
          _dadosChurn = responses[8].statusCode == 200 ? (jsonDecode(responses[8].body) ?? {}) : {};
          _dadosPrevisaoDemanda = responses[9].statusCode == 200 ? (jsonDecode(responses[9].body) ?? []) : [];
          _dadosVendasAcumuladas = responses[10].statusCode == 200 ? (jsonDecode(responses[10].body) ?? {}) : {};
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
        _mostrarErro('Não foi possível carregar os dados analíticos.');
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      _mostrarErro('Erro de conexão: $e');
    }
  }

  Future<void> _solicitarInsightsIA() async {
    setState(() => _isGerandoIA = true);
    try {
      final response = await http.get(
        _montarUri('/admin/ai-insights'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (!mounted) return;
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _insightIA = data['insight'] ?? 'Nenhum insight retornado.';
          _isGerandoIA = false;
        });
      } else {
        setState(() {
          _insightIA = 'Não foi possível conectar à IA do Box Smart no momento.';
          _isGerandoIA = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _insightIA = 'Erro de comunicação com o servidor de IA.';
        _isGerandoIA = false;
      });
    }
  }

  Future<void> _notificarClienteChurn(int clienteId, String nomeCliente) async {
    try {
      final response = await http.post(
        Uri.parse('${widget.baseUrl}/admin/notificacoes/churn/$clienteId'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Notificação de reconquista enviada para $nomeCliente!'),
            backgroundColor: const Color(0xFF059669),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      } else {
        _mostrarErro('Falha ao enviar notificação para $nomeCliente.');
      }
    } catch (e) {
      _mostrarErro('Erro de conexão com o servidor: $e');
    }
  }

  void _mostrarErro(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  String _formatarNomeStatus(String statusTecnico) {
    final s = statusTecnico.toLowerCase().trim();
    if (s.contains('concluido') || s.contains('concluído') || s.contains('entregue')) {
      return 'Concluído';
    }
    if (s.contains('cancelado')) return 'Cancelado';
    if (s.contains('saiu') || s.contains('entrega') || s.contains('transito') || s.contains('trânsito')) {
      return 'Saiu para Entrega';
    }
    if (s.contains('em_separacao') || s.contains('em separação')) {
      return 'Em Separação';
    }
    if (s.contains('separado')) return 'Separado';
    if (s.contains('pendente')) return 'Pendente';

    return statusTecnico
        .replaceAll('_', ' ')
        .split(' ')
        .map((str) => str.isNotEmpty ? '${str[0].toUpperCase()}${str.substring(1).toLowerCase()}' : '')
        .join(' ');
  }

  Map<String, double> _normalizarStatusPedidos(Map<String, dynamic> statusMap) {
    final Map<String, double> mapaConsolidado = {};
    statusMap.forEach((chave, valor) {
      final String nomeAmigavel = _formatarNomeStatus(chave);
      final double qtd = (valor as num).toDouble();
      mapaConsolidado[nomeAmigavel] = (mapaConsolidado[nomeAmigavel] ?? 0) + qtd;
    });
    return mapaConsolidado;
  }

  Color _corParaStatus(String status) {
    final s = status.toLowerCase();
    if (s.contains('concluído') || s.contains('concluido') || s.contains('entregue')) {
      return const Color(0xFF10B981);
    }
    if (s.contains('cancelado')) return const Color(0xFFEF4444);
    if (s.contains('entrega')) return const Color(0xFF0284C7);
    if (s.contains('separado')) return const Color(0xFF8B5CF6);
    if (s.contains('em separação')) return const Color(0xFF6366F1);
    return const Color(0xFFF59E0B);
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> resumo = _dadosResumo;
    final Map<String, dynamic> conversao = _dadosConversao;

    final int totalPedidos = resumo['total_pedidos'] ?? 0;
    final double faturamentoTotal = (resumo['faturamento_total'] ?? 0).toDouble();
    final Map<String, dynamic> statusPedidos = resumo['status_pedidos'] ?? {};

    final double taxaConversao = (conversao['taxa_conversao'] ?? 0.0).toDouble();
    final int concluidos = conversao['concluidos'] ?? 0;
    final int totalGeralConv = conversao['total_geral'] ?? 0;

    final Map<String, dynamic> membros = _desempenhoClube['membros'] ?? {};
    final Map<String, dynamic> comuns = _desempenhoClube['comuns'] ?? {};

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // BARRA SUPERIOR DE CONTEXTO E FILTROS
          Container(
            padding: EdgeInsets.fromLTRB(
              MediaQuery.sizeOf(context).width < 700 ? 12 : 24,
              MediaQuery.sizeOf(context).width < 700 ? 10 : 16,
              MediaQuery.sizeOf(context).width < 700 ? 12 : 24,
              MediaQuery.sizeOf(context).width < 700 ? 10 : 16,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 860;

                final tituloHeader = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Visão Estratégica & BI',
                          style: TextStyle(
                            fontSize: MediaQuery.sizeOf(context).width < 700 ? 16 : 18,
                            fontWeight: FontWeight.w800,
                            color: _corDarkSlate,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: const Text(
                            'TEMPO REAL',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1D4ED8),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Indicadores de faturamento, operação logística e inteligência preditiva.',
                      style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                  ],
                );

                final controlesDireita = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: _buildFiltrosPeriodo()),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: 'Atualizar indicadores',
                      child: InkWell(
                        onTap: _isLoading ? null : _carregarResumo,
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
                            size: 19,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                    ),
                  ],
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      tituloHeader,
                      const SizedBox(height: 12),
                      controlesDireita,
                    ],
                  );
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: tituloHeader),
                    const SizedBox(width: 16),
                    controlesDireita,
                  ],
                );
              },
            ),
          ),

          // CONTEÚDO ANALÍTICO
          Expanded(
            child: _isLoading
                ? Center(
              child: CircularProgressIndicator(color: _corPrimaria),
            )
                : RefreshIndicator(
              onRefresh: _carregarResumo,
              color: _corPrimaria,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 10.0 : 20.0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1360),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // --- LINHA 1: KPIs Principais ---
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final bool isTelaPequena = constraints.maxWidth < 920;

                            final kpis = [
                              _buildKpiCard(
                                'Faturamento Total',
                                _formatoMoeda.format(faturamentoTotal),
                                'Receita bruta no período',
                                Icons.account_balance_wallet_rounded,
                                const Color(0xFF059669),
                                const Color(0xFFECFDF5),
                              ),
                              _buildKpiCard(
                                'Total de Pedidos',
                                '$totalPedidos',
                                'Volume transacional',
                                Icons.receipt_long_rounded,
                                _corPrimaria,
                                const Color(0xFFEFF6FF),
                              ),
                              _buildKpiCard(
                                'Ticket Médio Geral',
                                totalPedidos > 0
                                    ? _formatoMoeda.format(faturamentoTotal / totalPedidos)
                                    : 'R\$ 0,00',
                                'Média por pedido realizado',
                                Icons.analytics_rounded,
                                const Color(0xFF7C3AED),
                                const Color(0xFFF5F3FF),
                              ),
                              _buildKpiCard(
                                'Taxa de Conversão',
                                '${taxaConversao.toStringAsFixed(1)}%',
                                '$concluidos concluídos de $totalGeralConv',
                                Icons.trending_up_rounded,
                                const Color(0xFF0284C7),
                                const Color(0xFFE0F2FE),
                              ),
                            ];

                            if (isTelaPequena) {
                              return Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: kpis[0]),
                                      const SizedBox(width: 12),
                                      Expanded(child: kpis[1]),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(child: kpis[2]),
                                      const SizedBox(width: 12),
                                      Expanded(child: kpis[3]),
                                    ],
                                  ),
                                ],
                              );
                            }

                            return Row(
                              children: [
                                Expanded(child: kpis[0]),
                                const SizedBox(width: 14),
                                Expanded(child: kpis[1]),
                                const SizedBox(width: 14),
                                Expanded(child: kpis[2]),
                                const SizedBox(width: 14),
                                Expanded(child: kpis[3]),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 18),

                        // --- LINHA 2: PAINEL DE LEAD TIME LOGÍSTICO ---
                        _buildBlocoLeadTime(),
                        const SizedBox(height: 18),

                        // --- LINHA 3: CONSULTORIA SMART IA + PREVISÃO DE DEMANDA ---
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final bool isTelaPequena = constraints.maxWidth < 920;
                            final areaIA = _buildAreaInteligenciaArtificial();
                            final areaDemanda = _buildBlocoPrevisaoDemanda();

                            if (isTelaPequena) {
                              return Column(
                                children: [
                                  areaIA,
                                  const SizedBox(height: 18),
                                  areaDemanda,
                                ],
                              );
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: areaIA),
                                const SizedBox(width: 18),
                                Expanded(flex: 2, child: areaDemanda),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 18),

                        // --- LINHA 4: GRÁFICO DE VENDAS ACUMULADAS VS META ---
                        _buildCardPadrao(
                          titulo: 'Vendas Acumuladas vs. Meta no Período',
                          icone: Icons.show_chart_rounded,
                          corIcone: _corPrimaria,
                          height: 370,
                          child: _buildGraficoVendasAcumuladas(),
                        ),
                        const SizedBox(height: 18),

                        // --- LINHA 5: Desempenho do Clube Prime + Comuns ---
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final bool isTelaPequena = constraints.maxWidth < 720;

                            final cardPrime = _buildKpiCard(
                              'Faturamento • Clube Prime',
                              _formatoMoeda.format((membros['faturamento'] ?? 0.0).toDouble()),
                              '${membros['total_pedidos'] ?? 0} pedidos • Ticket: ${_formatoMoeda.format((membros['ticket_medio'] ?? 0.0).toDouble())}',
                              Icons.workspace_premium_rounded,
                              const Color(0xFFD97706),
                              const Color(0xFFFEF3C7),
                            );

                            final cardComuns = _buildKpiCard(
                              'Faturamento • Clientes Comuns',
                              _formatoMoeda.format((comuns['faturamento'] ?? 0.0).toDouble()),
                              '${comuns['total_pedidos'] ?? 0} pedidos • Ticket: ${_formatoMoeda.format((comuns['ticket_medio'] ?? 0.0).toDouble())}',
                              Icons.person_outline_rounded,
                              const Color(0xFF475569),
                              const Color(0xFFF1F5F9),
                            );

                            if (isTelaPequena) {
                              return Column(
                                children: [
                                  cardPrime,
                                  const SizedBox(height: 12),
                                  cardComuns,
                                ],
                              );
                            }

                            return Row(
                              children: [
                                Expanded(child: cardPrime),
                                const SizedBox(width: 16),
                                Expanded(child: cardComuns),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 18),

                        // --- LINHA 6: RISCO DE CHURN DE CLIENTES PRIME ---
                        _buildBlocoRiscoChurn(),
                        const SizedBox(height: 18),

                        // --- LINHA 7: Gráficos de Status + Estoque Crítico ---
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final bool isTelaPequena = constraints.maxWidth < 920;

                            final cardStatus = _buildCardPadrao(
                              titulo: 'Distribuição por Status',
                              icone: Icons.donut_large_rounded,
                              corIcone: const Color(0xFF6366F1),
                              height: 350,
                              child: _buildGraficoStatus(statusPedidos),
                            );

                            final cardEstoque = _buildCardPadrao(
                              titulo: 'Estoque Crítico (${_produtosEstoqueCritico.length} itens)',
                              icone: Icons.warning_amber_rounded,
                              corIcone: const Color(0xFFDC2626),
                              height: 350,
                              child: _buildListaEstoque(),
                            );

                            if (isTelaPequena) {
                              return Column(
                                children: [
                                  cardStatus,
                                  const SizedBox(height: 18),
                                  cardEstoque,
                                ],
                              );
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 1, child: cardStatus),
                                const SizedBox(width: 18),
                                Expanded(flex: 1, child: cardEstoque),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 18),

                        // --- LINHA 8: Evolução + Top Produtos ---
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final bool isTelaPequena = constraints.maxWidth < 920;

                            final cardEvolucao = _buildCardPadrao(
                              titulo: 'Evolução Diária de Vendas',
                              icone: Icons.bar_chart_rounded,
                              corIcone: _corPrimaria,
                              height: 370,
                              child: _buildGraficoEvolucao(),
                            );

                            final cardTopProdutos = _buildCardPadrao(
                              titulo: 'Top 5 Mais Vendidos',
                              icone: Icons.emoji_events_outlined,
                              corIcone: const Color(0xFFD97706),
                              height: 370,
                              child: _buildListaTopProdutos(),
                            );

                            if (isTelaPequena) {
                              return Column(
                                children: [
                                  cardEvolucao,
                                  const SizedBox(height: 18),
                                  cardTopProdutos,
                                ],
                              );
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: cardEvolucao),
                                const SizedBox(width: 18),
                                Expanded(flex: 2, child: cardTopProdutos),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 18),

                        // --- LINHA 9: Faturamento por Categoria ---
                        _buildCardPadrao(
                          titulo: 'Faturamento por Categoria',
                          icone: Icons.category_outlined,
                          corIcone: const Color(0xFF0D9488),
                          height: 370,
                          child: _buildGraficoCategoria(),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // WIDGETS E COMPONENTES VISUAIS
  // ==========================================

  Widget _buildFiltrosPeriodo() {
    final filtros = [
      {'label': 'Hoje', 'value': 'hoje'},
      {'label': '7 dias', 'value': '7dias'},
      {'label': 'Este Mês', 'value': 'este_mes'},
      {'label': 'Todo o Histórico', 'value': 'todos'},
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: filtros.map((f) {
            final bool isSelected = _filtroPeriodo == f['value'];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: InkWell(
                onTap: () {
                  if (_filtroPeriodo != f['value']) {
                    setState(() => _filtroPeriodo = f['value']!);
                    _carregarResumo();
                  }
                },
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: isSelected
                        ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                        : null,
                  ),
                  child: Text(
                    f['label']!,
                    style: TextStyle(
                      color: isSelected ? _corDarkSlate : const Color(0xFF64748B),
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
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
  }

  Widget _buildBlocoLeadTime() {
    final bool isMobileLayout = MediaQuery.sizeOf(context).width < 700;
    final num sepMin = _dadosLeadTime['tempo_medio_separacao_minutos'] ?? 0;
    final num entMin = _dadosLeadTime['tempo_medio_entrega_minutos'] ?? 0;
    final num totalMin = _dadosLeadTime['lead_time_total_minutos'] ?? 0;

    return Container(
      padding: EdgeInsets.all(isMobileLayout ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: _corDarkSlate.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(Icons.speed_rounded, size: 18, color: _corPrimaria),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Tempo Médio de Ciclo Logístico (Lead Time)',
                  style: TextStyle(
                    fontSize: isMobileLayout ? 14 : 15,
                    fontWeight: FontWeight.w800,
                    color: _corDarkSlate,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isMobileLayout ? 12 : 16),
          if (isMobileLayout)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildItemLeadTime(
                  'Separação em Loja',
                  '${sepMin.toStringAsFixed(1)} min',
                  Icons.inventory_2_outlined,
                  const Color(0xFFD97706),
                  expand: false,
                ),
                const SizedBox(height: 8),
                _buildItemLeadTime(
                  'Tempo de Rota',
                  '${entMin.toStringAsFixed(1)} min',
                  Icons.delivery_dining_outlined,
                  const Color(0xFF7C3AED),
                  expand: false,
                ),
                const SizedBox(height: 8),
                _buildItemLeadTime(
                  'Ciclo Total do Pedido',
                  '${totalMin.toStringAsFixed(1)} min',
                  Icons.timer_outlined,
                  const Color(0xFF059669),
                  expand: false,
                ),
              ],
            )
          else
            Row(
              children: [
                _buildItemLeadTime(
                  'Separação em Loja',
                  '${sepMin.toStringAsFixed(1)} min',
                  Icons.inventory_2_outlined,
                  const Color(0xFFD97706),
                ),
                const SizedBox(width: 12),
                _buildItemLeadTime(
                  'Tempo de Rota',
                  '${entMin.toStringAsFixed(1)} min',
                  Icons.delivery_dining_outlined,
                  const Color(0xFF7C3AED),
                ),
                const SizedBox(width: 12),
                _buildItemLeadTime(
                  'Ciclo Total do Pedido',
                  '${totalMin.toStringAsFixed(1)} min',
                  Icons.timer_outlined,
                  const Color(0xFF059669),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildItemLeadTime(
    String titulo,
    String valor,
    IconData icone,
    Color cor, {
    bool expand = true,
  }) {
    final Widget card = Container(
      padding: EdgeInsets.symmetric(
        horizontal: expand ? 14 : 12,
        vertical: expand ? 14 : 12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icone, color: cor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  valor,
                  style: TextStyle(
                    fontSize: expand ? 18 : 17,
                    fontWeight: FontWeight.w800,
                    color: _corDarkSlate,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return expand ? Expanded(child: card) : card;
  }

  Widget _buildBlocoPrevisaoDemanda() {
    return _buildCardPadrao(
      titulo: 'Previsão de Demanda (Próx. FDS)',
      icone: Icons.auto_graph_rounded,
      corIcone: const Color(0xFF2563EB),
      height: 310,
      child: _dadosPrevisaoDemanda.isEmpty
          ? const Center(
        child: Text(
          'Sem dados preditivos suficientes no período.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
      )
          : ListView.separated(
        itemCount: _dadosPrevisaoDemanda.length,
        separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
        itemBuilder: (context, index) {
          final item = _dadosPrevisaoDemanda[index];
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 9.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item['produto'] ?? '',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: Color(0xFF1E293B),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Text(
                    'Est. ${item['previsao_proximo_fds']} un',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1D4ED8),
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBlocoRiscoChurn() {
    final List clientes = _dadosChurn['clientes_em_risco'] ?? [];

    return Container(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: _corDarkSlate.withValues(alpha: 0.025),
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
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.person_off_outlined,
                        size: 18,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Alerta de Risco de Churn (Membros Clube Prime)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _corDarkSlate,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  '${_dadosChurn['total_risco_churn'] ?? 0} Inativos',
                  style: const TextStyle(
                    color: Color(0xFFDC2626),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          clientes.isEmpty
              ? Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_user_outlined, size: 17, color: Color(0xFF059669)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Nenhum membro do clube em risco de inatividade no momento.',
                    style: TextStyle(color: Color(0xFF475569), fontSize: 13),
                  ),
                ),
              ],
            ),
          )
              : ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: clientes.length,
            separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
            itemBuilder: (context, index) {
              final c = clientes[index];
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFFEF2F2),
                  child: const Icon(
                    Icons.person_off_outlined,
                    color: Color(0xFFDC2626),
                    size: 18,
                  ),
                ),
                title: Text(
                  c['nome'] ?? 'Cliente',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                subtitle: Text(
                  'Sem comprar há ${c['dias_sem_comprar']} dias (${c['ultimo_pedido_data']})',
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
                trailing: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _corPrimaria,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _notificarClienteChurn(
                    c['cliente_id'] ?? 0,
                    c['nome'] ?? 'Cliente',
                  ),
                  icon: const Icon(Icons.notifications_active_outlined, size: 14),
                  label: const Text(
                    'Notificar',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAreaInteligenciaArtificial() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 310),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E3A8A).withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -25,
            top: -25,
            child: CircleAvatar(
              radius: 70,
              backgroundColor: Colors.white.withValues(alpha: 0.04),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 14.0 : 22.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF60A5FA).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF60A5FA).withValues(alpha: 0.35),
                                ),
                              ),
                              child: const Icon(
                                Icons.auto_awesome_rounded,
                                color: Color(0xFF93C5FD),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Box Smart AI Insights',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF10B981).withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(
                              color: Color(0xFF34D399),
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _isGerandoIA
                        ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: CircularProgressIndicator(color: Color(0xFF93C5FD)),
                      ),
                    )
                        : Text(
                      _insightIA,
                      style: const TextStyle(
                        color: Color(0xFFE2E8F0),
                        fontSize: 13.5,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: _isGerandoIA ? null : _solicitarInsightsIA,
                    icon: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF0F172A), size: 16),
                    label: const Text(
                      'Gerar Nova Análise',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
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

  Widget _buildCardPadrao({
    required String titulo,
    required double height,
    required Widget child,
    IconData? icone,
    Color? corIcone,
  }) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: _corDarkSlate.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icone != null) ...[
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: (corIcone ?? _corPrimaria).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icone, size: 17, color: corIcone ?? _corPrimaria),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _corDarkSlate,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(child: child),
        ],
      ),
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: _corDarkSlate.withValues(alpha: 0.025),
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
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: _corDarkSlate,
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

  // ==========================================
  // CONSTRUÇÃO DE DADOS (GRÁFICOS E LISTAS)
  // ==========================================

  Widget _buildGraficoVendasAcumuladas() {
    final List serie = _dadosVendasAcumuladas['serie_historica'] ?? [];
    final double metaFaturamento =
    (_dadosVendasAcumuladas['meta_faturamento'] ?? 250000.0).toDouble();

    if (serie.isEmpty) {
      return const Center(
        child: Text(
          'Sem dados de vendas acumuladas no período.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
      );
    }

    double maxVenda = 0.0;
    for (var item in serie) {
      final double ac = (item['venda_acumulada'] ?? 0.0).toDouble();
      if (ac > maxVenda) maxVenda = ac;
    }
    double maxY = maxVenda > metaFaturamento ? maxVenda * 1.15 : metaFaturamento * 1.15;
    if (maxY == 0) maxY = 10000;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _buildLegendaItem('Período Atual', _corPrimaria),
            const SizedBox(width: 14),
            _buildLegendaItem('Período Anterior', const Color(0xFFEC4899)),
            const SizedBox(width: 14),
            _buildLegendaItem('Meta', const Color(0xFFD97706), isDashed: true),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: LineChart(
            LineChartData(
              maxY: maxY,
              minY: 0,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) => const FlLine(
                  color: Color(0xFFF1F5F9),
                  strokeWidth: 1,
                ),
              ),
              titlesData: FlTitlesData(
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 55,
                    getTitlesWidget: (value, meta) {
                      if (value == 0) return const SizedBox.shrink();
                      return Text(
                        'R\$ ${(value / 1000).toStringAsFixed(0)}k',
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final int idx = value.toInt();
                      if (idx >= 0 && idx < serie.length) {
                        final String diaStr = serie[idx]['dia'] ?? '';
                        final List<String> p = diaStr.split('/');
                        final String label = p.length >= 2 ? '${p[0]}/${p[1]}' : diaStr;
                        return Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: Text(
                            label,
                            style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: metaFaturamento,
                    color: const Color(0xFFD97706),
                    strokeWidth: 2,
                    dashArray: [8, 4],
                    label: HorizontalLineLabel(
                      show: true,
                      alignment: Alignment.topRight,
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      labelResolver: (line) =>
                      'META: R\$ ${(metaFaturamento / 1000).toStringAsFixed(0)}k',
                    ),
                  ),
                ],
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: List.generate(serie.length, (i) {
                    final double val = (serie[i]['venda_acumulada'] ?? 0.0).toDouble();
                    return FlSpot(i.toDouble(), val);
                  }),
                  isCurved: true,
                  color: _corPrimaria,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    color: _corPrimaria.withValues(alpha: 0.1),
                  ),
                ),
                LineChartBarData(
                  spots: List.generate(serie.length, (i) {
                    final double val =
                    (serie[i]['projecao_periodo_anterior'] ?? 0.0).toDouble();
                    return FlSpot(i.toDouble(), val);
                  }),
                  isCurved: true,
                  color: const Color(0xFFEC4899),
                  barWidth: 2,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLegendaItem(String label, Color color, {bool isDashed = false}) {
    return Row(
      children: [
        Container(
          width: 14,
          height: isDashed ? 3 : 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildListaEstoque() {
    if (_produtosEstoqueCritico.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFA7F3D0)),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_outline_rounded, color: Color(0xFF059669), size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Estoque saudável. Nenhum item abaixo do limite.',
                style: TextStyle(
                  color: Color(0xFF065F46),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: _produtosEstoqueCritico.length,
      separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
      itemBuilder: (context, index) {
        final prod = _produtosEstoqueCritico[index];
        final double preco = (prod['preco'] ?? 0.0).toDouble();

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prod['nome'] ?? 'Produto',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    Text(
                      _formatoMoeda.format(preco),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  '${prod['estoque']} un restantes',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFDC2626),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildListaTopProdutos() {
    if (_produtosMaisVendidos.isEmpty) {
      return const Center(
        child: Text(
          'Nenhuma venda registrada.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
      );
    }

    return ListView.separated(
      itemCount: _produtosMaisVendidos.length,
      separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
      itemBuilder: (context, index) {
        final prod = _produtosMaisVendidos[index];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 9.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: index == 0
                            ? const Color(0xFFFEF3C7)
                            : const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${index + 1}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: index == 0
                                ? const Color(0xFFD97706)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        prod['nome'] ?? 'Produto',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: Color(0xFF1E293B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${prod['quantidade']} un',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _corDarkSlate,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGraficoStatus(Map<String, dynamic> statusPedidos) {
    if (statusPedidos.isEmpty) {
      return const Center(
        child: Text(
          'Nenhum pedido no período.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
      );
    }

    final statusNormalizado = _normalizarStatusPedidos(statusPedidos);

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 38,
              sections: _criarSecoesGrafico(statusNormalizado),
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: statusNormalizado.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5.0),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _corParaStatus(entry.key),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${entry.key} (${entry.value.toInt()})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildGraficoEvolucao() {
    if (_ticketMedioDiario.isEmpty) {
      return const Center(
        child: Text(
          'Sem dados diários.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: _calcularMaxY(),
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              return BarTooltipItem(
                _formatoMoeda.format(rod.toY),
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final int idx = value.toInt();
                if (idx >= 0 && idx < _ticketMedioDiario.length) {
                  final String dataStr = _ticketMedioDiario[idx]['data'];
                  final List<String> p = dataStr.split('-');
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      p.length == 3 ? '${p[2]}/${p[1]}' : dataStr,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                }
                return const Text('');
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 55,
              getTitlesWidget: (value, meta) {
                return Text(
                  'R\$ ${value.toInt()}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF94A3B8),
                  ),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) => const FlLine(
            color: Color(0xFFF1F5F9),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: _criarBarrasDiarias(),
      ),
    );
  }

  Widget _buildGraficoCategoria() {
    if (_faturamentoCategoria.isEmpty) {
      return const Center(
        child: Text(
          'Sem dados de categorias.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: _calcularMaxYCategoria(),
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final cat = _faturamentoCategoria[group.x.toInt()]['categoria'] ?? '';
              return BarTooltipItem(
                '$cat\n${_formatoMoeda.format(rod.toY)}',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final int idx = value.toInt();
                if (idx >= 0 && idx < _faturamentoCategoria.length) {
                  final String nome = _faturamentoCategoria[idx]['categoria'] ?? '';
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      nome.length > 10 ? '${nome.substring(0, 9)}.' : nome,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                }
                return const Text('');
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 55,
              getTitlesWidget: (value, meta) {
                return Text(
                  'R\$ ${value.toInt()}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF94A3B8),
                  ),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) => const FlLine(
            color: Color(0xFFF1F5F9),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: _criarBarrasCategorias(),
      ),
    );
  }

  double _calcularMaxY() {
    if (_ticketMedioDiario.isEmpty) return 100.0;
    double max = 0;
    for (var item in _ticketMedioDiario) {
      final double fat = (item['faturamento'] ?? 0).toDouble();
      if (fat > max) max = fat;
    }
    return max == 0 ? 100.0 : max * 1.2;
  }

  double _calcularMaxYCategoria() {
    if (_faturamentoCategoria.isEmpty) return 100.0;
    double max = 0;
    for (var item in _faturamentoCategoria) {
      final double fat = (item['faturamento'] ?? 0).toDouble();
      if (fat > max) max = fat;
    }
    return max == 0 ? 100.0 : max * 1.2;
  }

  List<BarChartGroupData> _criarBarrasDiarias() {
    return List.generate(_ticketMedioDiario.length, (i) {
      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: (_ticketMedioDiario[i]['faturamento'] ?? 0).toDouble(),
            color: _corPrimaria,
            width: 18,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ],
      );
    });
  }

  List<BarChartGroupData> _criarBarrasCategorias() {
    return List.generate(_faturamentoCategoria.length, (i) {
      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: (_faturamentoCategoria[i]['faturamento'] ?? 0).toDouble(),
            color: const Color(0xFF0D9488),
            width: 20,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ],
      );
    });
  }

  List<PieChartSectionData> _criarSecoesGrafico(Map<String, dynamic> statusMap) {
    return statusMap.entries.map((entry) {
      final double valor = (entry.value as num).toDouble();
      return PieChartSectionData(
        color: _corParaStatus(entry.key),
        value: valor,
        title: '${valor.toInt()}',
        radius: 40,
        titleStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      );
    }).toList();
  }
}