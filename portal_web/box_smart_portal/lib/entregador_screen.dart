import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class EntregadorScreen extends StatefulWidget {
  final String baseUrl;
  final String token;

  const EntregadorScreen({
    super.key,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<EntregadorScreen> createState() => _EntregadorScreenState();
}

class _EntregadorScreenState extends State<EntregadorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _pedidosParaColetar = [];
  List<dynamic> _pedidosEmRota = [];
  List<dynamic> _pedidosConcluidos = [];
  bool _isLoading = true;
  bool _mostrarPainelFinanceiro = true;

  final ServicoRastreamentoEntregador _servicoRastreamento =
  ServicoRastreamentoEntregador();

  final NumberFormat _formatoMoeda =
  NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _carregarPedidos();
  }

  @override
  void dispose() {
    _servicoRastreamento.pararEnvio();
    _tabController.dispose();
    super.dispose();
  }

  // ==========================================
  // FORMATADORES E UTILITÁRIOS
  // ==========================================

  String _formatarDataHora(String? isoString) {
    if (isoString == null || isoString.isEmpty) return '--';
    try {
      final dt = DateTime.parse(isoString).toLocal();
      return DateFormat("dd/MM/yyyy 'às' HH:mm").format(dt);
    } catch (_) {
      return '--';
    }
  }

  String _obterEnderecoEntregaFormatado(dynamic pedido) {
    final String? endPedido = pedido['endereco_entrega']?.toString().trim();
    if (endPedido != null &&
        endPedido.isNotEmpty &&
        endPedido != 'Endereço não informado') {
      return endPedido;
    }

    final Map<String, dynamic> cliente =
    pedido['cliente'] is Map<String, dynamic> ? pedido['cliente'] : {};
    final String? endCliente = cliente['endereco']?.toString().trim();
    if (endCliente != null && endCliente.isNotEmpty) {
      return endCliente;
    }

    return 'Endereço não informado';
  }

  String _formatarQuantidadeItem(Map<String, dynamic> item) {
    final double qtd = (item['quantidade'] as num?)?.toDouble() ?? 1.0;
    final String unidade =
    (item['unidade'] ?? '').toString().trim().toLowerCase();
    final bool ehPesavel = unidade == 'kg' || unidade == 'g' || (qtd % 1 != 0);

    final String qtdStr = qtd % 1 == 0
        ? qtd.toInt().toString()
        : qtd
        .toStringAsFixed(3)
        .replaceAll(RegExp(r'0*$'), '')
        .replaceAll(RegExp(r'\.$'), '')
        .replaceAll('.', ',');

    return ehPesavel ? '$qtdStr ${unidade.isNotEmpty ? unidade : 'kg'}' : '$qtdStr un';
  }

  // ==========================================
  // REQUISIÇÕES HTTP
  // ==========================================

  Future<void> _carregarPedidos() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/admin/pedidos'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> todosPedidos = jsonDecode(response.body);

        final List<dynamic> coletar = [];
        final List<dynamic> emRota = [];
        final List<dynamic> concluidos = [];

        for (var p in todosPedidos) {
          final String status = (p['status'] ?? '').toString().toUpperCase();
          if (status == 'SAIU_PARA_ENTREGA' || status == 'EM_TRANSITO') {
            emRota.add(p);
          } else if (status == 'ENTREGUE' ||
              status == 'CONCLUIDO' ||
              status == 'CANCELADO') {
            concluidos.add(p);
          } else {
            coletar.add(p);
          }
        }

        if (mounted) {
          setState(() {
            _pedidosParaColetar = coletar;
            _pedidosEmRota = emRota;
            _pedidosConcluidos = concluidos;
            _isLoading = false;
          });

          if (emRota.isNotEmpty) {
            _servicoRastreamento.iniciarEnvioLocalizacao(
              pedidoId: emRota.first['id'],
              token: widget.token,
              baseUrl: widget.baseUrl,
            );
          }
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
        _mostrarSnackBar('Erro ao carregar entregas (${response.statusCode}).',
            eErro: true);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      _mostrarSnackBar('Erro de conexão: $e', eErro: true);
    }
  }

  Future<void> _atualizarStatus(int pedidoId, String novoStatus,
      {String? codigoOtp}) async {
    try {
      final response = await http.put(
        Uri.parse('${widget.baseUrl}/pedidos/$pedidoId/status'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'status': novoStatus,
          if (codigoOtp != null && codigoOtp.isNotEmpty)
            'codigo_confirmacao': codigoOtp,
        }),
      );

      if (response.statusCode == 200) {
        await _carregarPedidos();

        if ((novoStatus == 'SAIU_PARA_ENTREGA' || novoStatus == 'EM_TRANSITO') &&
            mounted) {
          setState(() {
            _tabController.index = 1;
          });
        }

        if (novoStatus == 'SAIU_PARA_ENTREGA' || novoStatus == 'EM_TRANSITO') {
          _servicoRastreamento.iniciarEnvioLocalizacao(
            pedidoId: pedidoId,
            token: widget.token,
            baseUrl: widget.baseUrl,
          );
        } else if (novoStatus == 'ENTREGUE' || novoStatus == 'CANCELADO') {
          _servicoRastreamento.pararEnvio();
        }

        _mostrarSnackBar('Pedido #$pedidoId atualizado com sucesso!');
      } else {
        final err = jsonDecode(response.body);
        _mostrarSnackBar(
            err['detail'] ?? 'Erro ao atualizar o status do pedido.',
            eErro: true);
      }
    } catch (e) {
      _mostrarSnackBar('Erro de conexão: $e', eErro: true);
    }
  }

  // ==========================================
  // INTEGRAÇÃO COM MAPAS E WHATSAPP
  // ==========================================

  Future<void> _abrirNavegacaoRota(String endereco) async {
    final String query = Uri.encodeComponent(endereco);
    final Uri mapsUrl = Uri.parse(
        "https://www.google.com/maps/dir/?api=1&destination=$query&travelmode=driving");

    try {
      final bool launched = await launchUrl(
        mapsUrl,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        _mostrarSnackBar('Não foi possível abrir o aplicativo de mapas.',
            eErro: true);
      }
    } catch (e) {
      _mostrarSnackBar('Erro ao disparar rota: $e', eErro: true);
    }
  }

  Future<void> _abrirWhatsApp(
      String telefone, String nomeCliente, int pedidoId) async {
    String numLimpo = telefone.replaceAll(RegExp(r'\D'), '');
    if (numLimpo.isEmpty) {
      _mostrarSnackBar('Número de telefone inválido.', eErro: true);
      return;
    }

    if (!numLimpo.startsWith('55') && numLimpo.length <= 11) {
      numLimpo = '55$numLimpo';
    }

    final String msg = Uri.encodeComponent(
      'Olá $nomeCliente, sou o entregador do Box Smart! Estou a caminho do seu endereço para entregar o Pedido #$pedidoId.',
    );

    final Uri waUrl = Uri.parse('https://wa.me/$numLimpo?text=$msg');

    try {
      final bool launched =
      await launchUrl(waUrl, mode: LaunchMode.externalApplication);
      if (!launched) {
        _mostrarSnackBar('Não foi possível abrir o WhatsApp.', eErro: true);
      }
    } catch (e) {
      _mostrarSnackBar('Erro ao abrir o WhatsApp: $e', eErro: true);
    }
  }

  void _mostrarSnackBar(String mensagem, {bool eErro = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor:
        eErro ? const Color(0xFFDC2626) : const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ==========================================
  // MODAL DE CONFIRMAÇÃO DE ENTREGA
  // ==========================================

  void _exibirModalConfirmacaoEntrega(int pedidoId, String formaPagamento,
      double valorTotal, double trocoPara, bool estaPago) {
    final TextEditingController otpController = TextEditingController();
    bool cobrancaConferida = estaPago;
    final double trocoALevar =
    (trocoPara > valorTotal) ? (trocoPara - valorTotal) : 0.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 540),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  top: 20,
                  left: 22,
                  right: 22,
                  bottom: MediaQuery.of(context).viewInsets.bottom +
                      MediaQuery.of(context).padding.bottom +
                      24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.check_circle_outline_rounded,
                                  color: Color(0xFF059669), size: 20),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Finalizar Entrega #$pedidoId',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded,
                              color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: Color(0xFFE2E8F0)),
                    if (!estaPago) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.payments_rounded,
                                    color: Color(0xFFD97706)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Cobrar do Cliente: ${_formatoMoeda.format(valorTotal)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF92400E),
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (trocoPara > 0) ...[
                              const SizedBox(height: 8),
                              Text(
                                '• Forma: $formaPagamento',
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFFB45309),
                                    fontWeight: FontWeight.w500),
                              ),
                              Text(
                                '• Troco recebido para: ${_formatoMoeda.format(trocoPara)}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFFB45309),
                                    fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '• Entregar de troco: ${_formatoMoeda.format(trocoALevar)}',
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    color: Color(0xFFB45309),
                                    fontWeight: FontWeight.w800),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFF059669),
                        title: const Text(
                          'Confirmo que recebi o valor e entreguei o troco (se houver)',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        value: cobrancaConferida,
                        onChanged: (val) => setStateModal(
                                () => cobrancaConferida = val ?? false),
                      ),
                      const SizedBox(height: 12),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.verified_rounded,
                                color: Color(0xFF059669)),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Pedido pago via Aplicativo. Não cobrar do cliente.',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF065F46),
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    const Text(
                      'Código de Confirmação / OTP (Opcional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: otpController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: InputDecoration(
                        hintText: 'Ex: 4821',
                        prefixIcon: const Icon(Icons.pin_outlined),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                              color: Color(0xFF2563EB), width: 1.5),
                        ),
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text(
                          'CONFIRMAR E FINALIZAR',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        onPressed: !cobrancaConferida
                            ? null
                            : () {
                          Navigator.pop(context);
                          _atualizarStatus(
                            pedidoId,
                            'ENTREGUE',
                            codigoOtp:
                            otpController.text.trim().isNotEmpty
                                ? otpController.text.trim()
                                : null,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // WIDGET DE GESTÃO FINANCEIRA
  // ==========================================

  Widget _buildCardGestaoFinanceira() {
    double totalDinheiro = 0.0;
    double totalCartao = 0.0;
    double totalApp = 0.0;
    int qtdConcluidas = 0;

    for (var p in _pedidosConcluidos) {
      final String status = (p['status'] ?? '').toString().toUpperCase();
      if (status == 'ENTREGUE' || status == 'CONCLUIDO') {
        qtdConcluidas++;
        final double valor =
            double.tryParse(p['total']?.toString() ?? '0') ?? 0.0;

        final String formaRaw =
        (p['forma_pagamento'] ?? p['metodo_pagamento'] ?? '').toString();
        final String forma = formaRaw
            .toUpperCase()
            .replaceAll('ÃO', 'AO')
            .replaceAll('Ã', 'A')
            .replaceAll('É', 'E')
            .replaceAll('Ê', 'E')
            .replaceAll('Á', 'A');

        final bool estaPago = p['esta_pago'] == true ||
            (forma.contains('PIX') && !forma.contains('ENTREGA')) ||
            forma.contains('PAGO') ||
            forma.contains('ONLINE');

        if (estaPago) {
          totalApp += valor;
        } else if (forma.contains('CARTAO') ||
            forma.contains('CREDITO') ||
            forma.contains('DEBITO') ||
            forma.contains('MAQUININHA')) {
          totalCartao += valor;
        } else if (forma.contains('DINHEIRO')) {
          totalDinheiro += valor;
        } else {
          totalApp += valor;
        }
      }
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E293B)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _mostrarPainelFinanceiro = !_mostrarPainelFinanceiro;
              });
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.account_balance_wallet_rounded,
                            color: Color(0xFF38BDF8), size: 18),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Prestação de Contas do Dia',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$qtdConcluidas entregas',
                          style: const TextStyle(
                            color: Color(0xFFCBD5E1),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        _mostrarPainelFinanceiro
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: const Color(0xFF94A3B8),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_mostrarPainelFinanceiro) ...[
            const Divider(color: Color(0xFF1E293B), height: 1),
            Padding(
              padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 10.0 : 16.0),
              child: Row(
                children: [
                  Expanded(
                    child: _buildItemFinanceiro(
                      rotulo: 'A prestar em Dinheiro',
                      valor: _formatoMoeda.format(totalDinheiro),
                      cor: const Color(0xFF34D399),
                      icone: Icons.payments_outlined,
                      destaque: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildItemFinanceiro(
                      rotulo: 'Cartão (Maquininha)',
                      valor: _formatoMoeda.format(totalCartao),
                      cor: const Color(0xFF38BDF8),
                      icone: Icons.credit_card_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildItemFinanceiro(
                      rotulo: 'Pago no App',
                      valor: _formatoMoeda.format(totalApp),
                      cor: const Color(0xFFC084FC),
                      icone: Icons.smartphone_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildItemFinanceiro({
    required String rotulo,
    required String valor,
    required Color cor,
    required IconData icone,
    bool destaque = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: destaque
            ? cor.withValues(alpha: 0.14)
            : const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: destaque
              ? cor.withValues(alpha: 0.6)
              : const Color(0xFF334155),
          width: destaque ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, size: 15, color: cor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  rotulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF94A3B8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              valor,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: destaque ? cor : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CONSTRUÇÃO DA TELA (BUILD)
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final bool gpsAtivo = _pedidosEmRota.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // CABEÇALHO INTERNO + ABAS SEGMENTADAS
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 760;

                final headerLeft = Row(
                  children: [
                    const Text(
                      'Central de Entregas',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (gpsAtivo) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.gps_fixed_rounded,
                                size: 12, color: Color(0xFF059669)),
                            SizedBox(width: 4),
                            Text(
                              'GPS ATIVO',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                );

                final tabsWidget = Container(
                  padding: EdgeInsets.all(isCompact ? 3 : 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: isCompact,
                    tabAlignment: isCompact
                        ? TabAlignment.start
                        : TabAlignment.fill,
                    labelPadding: isCompact
                        ? const EdgeInsets.symmetric(horizontal: 6)
                        : null,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    labelColor: const Color(0xFF0F172A),
                    unselectedLabelColor: const Color(0xFF64748B),
                    labelStyle: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: isCompact ? 11.5 : 13),
                    unselectedLabelStyle: TextStyle(
                        fontWeight: FontWeight.w500, fontSize: isCompact ? 11.5 : 13),
                    tabs: [
                      _buildBadgeTab('Coletar', _pedidosParaColetar.length,
                          const Color(0xFF2563EB)),
                      _buildBadgeTab('Em Rota', _pedidosEmRota.length,
                          const Color(0xFFD97706)),
                      _buildBadgeTab('Concluídas', _pedidosConcluidos.length,
                          const Color(0xFF059669)),
                    ],
                  ),
                );

                final refreshBtn = Tooltip(
                  message: 'Atualizar entregas',
                  child: InkWell(
                    onTap: _isLoading ? null : _carregarPedidos,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 40,
                      width: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Icon(Icons.refresh_rounded,
                          color: Color(0xFF334155), size: 20),
                    ),
                  ),
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: headerLeft),
                          refreshBtn,
                        ],
                      ),
                      const SizedBox(height: 12),
                      tabsWidget,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(flex: 3, child: headerLeft),
                    Expanded(flex: 5, child: tabsWidget),
                    const SizedBox(width: 12),
                    refreshBtn,
                  ],
                );
              },
            ),
          ),

          // CORPO
          Expanded(
            child: _isLoading
                ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
                : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Column(
                  children: [
                    _buildCardGestaoFinanceira(),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildListaAba(_pedidosParaColetar,
                              statusAba: 'COLETAR'),
                          _buildListaAba(_pedidosEmRota,
                              statusAba: 'ROTA'),
                          _buildListaAba(_pedidosConcluidos,
                              statusAba: 'CONCLUIDAS'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgeTab(String label, int quantidade, Color cor) {
    return Tab(
      height: 36,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$quantidade',
              style: TextStyle(
                color: cor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListaAba(List<dynamic> lista, {required String statusAba}) {
    if (lista.isEmpty) {
      return RefreshIndicator(
        onRefresh: _carregarPedidos,
        child: ListView(
          children: [
            const SizedBox(height: 80),
            Center(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      statusAba == 'CONCLUIDAS'
                          ? Icons.task_alt_rounded
                          : Icons.delivery_dining_outlined,
                      size: 42,
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    statusAba == 'COLETAR'
                        ? 'Nenhum pedido aguardando coleta.'
                        : statusAba == 'ROTA'
                        ? 'Nenhuma entrega em andamento.'
                        : 'Nenhum histórico recente.',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _carregarPedidos,
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          MediaQuery.sizeOf(context).width < 700 ? 8 : 16,
          MediaQuery.sizeOf(context).width < 700 ? 10 : 14,
          MediaQuery.sizeOf(context).width < 700 ? 8 : 16,
          MediaQuery.of(context).padding.bottom + 40,
        ),
        itemCount: lista.length,
        itemBuilder: (context, index) {
          return _buildCardPedidoOtimizado(lista[index], statusAba: statusAba);
        },
      ),
    );
  }

  // ==========================================
  // CARD DE PEDIDO INDIVIDUAL
  // ==========================================

  Widget _buildCardPedidoOtimizado(dynamic pedido,
      {required String statusAba}) {
    final int id = pedido['id'];
    final double total =
        double.tryParse(pedido['total']?.toString() ?? '0') ?? 0.0;

    final String endereco = _obterEnderecoEntregaFormatado(pedido);

    final Map<String, dynamic> cliente =
    pedido['cliente'] is Map<String, dynamic> ? pedido['cliente'] : {};
    final String nomeCliente =
        cliente['nome'] ?? pedido['cliente_nome'] ?? 'Cliente';
    final String telefone = cliente['telefone'] ?? 'Sem telefone';
    final List itens = pedido['itens'] ?? [];

    final String formaPagamento = pedido['forma_pagamento'] ??
        pedido['metodo_pagamento'] ??
        'Dinheiro na Entrega';

    final String formaNorm = formaPagamento
        .toUpperCase()
        .replaceAll('ÃO', 'AO')
        .replaceAll('Ã', 'A')
        .replaceAll('Á', 'A');

    final bool estaPago = pedido['esta_pago'] == true ||
        (formaNorm.contains('PIX') && !formaNorm.contains('ENTREGA'));

    final double trocoPara =
        double.tryParse(pedido['troco_para']?.toString() ?? '0') ?? 0.0;
    final double valorTrocoALevar =
    (trocoPara > total) ? (trocoPara - total) : 0.0;

    final String separadorNome = pedido['separado_por'] ?? 'Não informado';
    final String entregadorNome =
        pedido['entregador_nome'] ?? 'Entregador Box Smart';

    final Color corStatus = statusAba == 'CONCLUIDAS'
        ? const Color(0xFF059669)
        : statusAba == 'ROTA'
        ? const Color(0xFFD97706)
        : const Color(0xFF2563EB);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          initiallyExpanded: statusAba == 'ROTA',
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: corStatus.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              statusAba == 'CONCLUIDAS'
                  ? Icons.check_rounded
                  : statusAba == 'ROTA'
                  ? Icons.navigation_rounded
                  : Icons.inventory_2_rounded,
              color: corStatus,
              size: 20,
            ),
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '#$id',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    nomeCliente,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Text(
                _formatoMoeda.format(total),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 14, color: Color(0xFF64748B)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        endereco,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: estaPago
                        ? const Color(0xFFECFDF5)
                        : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: estaPago
                          ? const Color(0xFFA7F3D0)
                          : const Color(0xFFFCD34D),
                    ),
                  ),
                  child: Text(
                    estaPago
                        ? 'PAGO NO APP'
                        : (trocoPara > 0
                        ? 'COBRAR NA ENTREGA (TROCO P/ ${_formatoMoeda.format(trocoPara)})'
                        : 'COBRAR NA ENTREGA'),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: estaPago
                          ? const Color(0xFF065F46)
                          : const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
          ),
          children: [
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Container(
              color: const Color(0xFFF8FAFC),
              padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 10.0 : 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: estaPago
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: estaPago
                            ? const Color(0xFFA7F3D0)
                            : const Color(0xFFFCD34D),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          estaPago
                              ? Icons.verified_rounded
                              : Icons.account_balance_wallet_rounded,
                          color: estaPago
                              ? const Color(0xFF059669)
                              : const Color(0xFFD97706),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                estaPago
                                    ? 'Pagamento Confirmado'
                                    : 'Cobrança Pendente na Entrega',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: estaPago
                                      ? const Color(0xFF065F46)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                estaPago
                                    ? 'Cliente pagou via aplicativo ($formaPagamento).'
                                    : (trocoPara > 0
                                    ? 'Receber ${_formatoMoeda.format(total)} • Levar ${_formatoMoeda.format(valorTrocoALevar)} de troco (Troco p/ ${_formatoMoeda.format(trocoPara)})'
                                    : 'Receber ${_formatoMoeda.format(total)} via $formaPagamento.'),
                                style: const TextStyle(
                                    fontSize: 12, color: Color(0xFF334155)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.person_outline_rounded,
                          size: 18, color: Color(0xFF64748B)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          nomeCliente,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      if (telefone != 'Sem telefone') ...[
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.chat_rounded, size: 14),
                          label: const Text('WhatsApp',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                          onPressed: () =>
                              _abrirWhatsApp(telefone, nomeCliente, id),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF1D4ED8),
                            side: const BorderSide(color: Color(0xFFBFDBFE)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.phone_outlined, size: 14),
                          label: const Text('Ligar',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                          onPressed: () =>
                              launchUrl(Uri.parse("tel:$telefone")),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Endereço de Entrega:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    endereco,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF1E293B),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0284C7),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFFBAE6FD)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.map_outlined, size: 19),
                      label: const Text(
                        'TRAÇAR ROTA NO GOOGLE MAPS',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 12.5),
                      ),
                      onPressed: () => _abrirNavegacaoRota(endereco),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildTimelineWidget(pedido),
                  const SizedBox(height: 16),
                  Text(
                    'Itens do Pedido (${itens.length}):',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: itens.map((item) {
                        final Map<String, dynamic> itemMap =
                        Map<String, dynamic>.from(item as Map);
                        final String nomeProd = itemMap['nome'] ??
                            itemMap['nome_produto'] ??
                            'Produto';
                        final String qtdFormatada =
                        _formatarQuantidadeItem(itemMap);

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3.0),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  qtdFormatada,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  nomeProd,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.inventory_2_outlined,
                                size: 15, color: Color(0xFF2563EB)),
                            const SizedBox(width: 6),
                            const Text(
                              'Separado no Estoque por: ',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFF64748B)),
                            ),
                            Text(
                              separadorNome,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                        if (statusAba == 'CONCLUIDAS' ||
                            statusAba == 'ROTA') ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.delivery_dining_outlined,
                                  size: 15, color: Color(0xFF059669)),
                              const SizedBox(width: 6),
                              const Text(
                                'Entregue por: ',
                                style: TextStyle(
                                    fontSize: 12, color: Color(0xFF64748B)),
                              ),
                              Text(
                                entregadorNome,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF059669),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (statusAba == 'COLETAR')
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4ED8),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.delivery_dining_rounded),
                        label: const Text(
                          'INICIAR ROTA DE ENTREGA',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13.5),
                        ),
                        onPressed: () =>
                            _atualizarStatus(id, 'SAIU_PARA_ENTREGA'),
                      ),
                    ),
                  if (statusAba == 'ROTA')
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: const Text(
                          'CONCLUIR ENTREGA',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13.5),
                        ),
                        onPressed: () => _exibirModalConfirmacaoEntrega(
                            id, formaPagamento, total, trocoPara, estaPago),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // WIDGET DE TIMELINE
  // ==========================================

  Widget _buildTimelineWidget(dynamic pedido) {
    final String dCriacao = _formatarDataHora(pedido['data_criacao']);
    final String dSeparado = _formatarDataHora(pedido['data_separado']);
    final String dSaiu = _formatarDataHora(pedido['data_saiu_entrega']);
    final String dConcluido = _formatarDataHora(pedido['data_concluido']);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Timeline do Pedido',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 10),
          _buildTimelineStep('Pedido Recebido', dCriacao, dCriacao != '--',
              ePrimeiro: true),
          _buildTimelineStep(
              'Separado no Estoque', dSeparado, dSeparado != '--'),
          _buildTimelineStep('Saiu para Entrega', dSaiu, dSaiu != '--'),
          _buildTimelineStep(
              'Entrega Concluída', dConcluido, dConcluido != '--',
              eUltimo: true),
        ],
      ),
    );
  }

  Widget _buildTimelineStep(String titulo, String dataHora, bool concluido,
      {bool ePrimeiro = false, bool eUltimo = false}) {
    final Color corBase =
    concluido ? const Color(0xFF059669) : const Color(0xFFCBD5E1);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: corBase,
                shape: BoxShape.circle,
              ),
            ),
            if (!eUltimo)
              Container(
                width: 2,
                height: 20,
                color: concluido
                    ? const Color(0xFFA7F3D0)
                    : const Color(0xFFE2E8F0),
              ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: concluido ? FontWeight.w700 : FontWeight.normal,
                  color: concluido
                      ? const Color(0xFF0F172A)
                      : const Color(0xFF64748B),
                ),
              ),
              Text(
                dataHora,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: concluido ? FontWeight.w600 : FontWeight.normal,
                  color: concluido
                      ? const Color(0xFF475569)
                      : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ==========================================
// SERVIÇO DE RASTREAMENTO GPS
// ==========================================
class ServicoRastreamentoEntregador {
  Timer? _timer;

  void iniciarEnvioLocalizacao({
    required int pedidoId,
    required String token,
    required String baseUrl,
  }) {
    pararEnvio();

    _timer = Timer.periodic(const Duration(seconds: 10), (timer) async {
      try {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
          if (permission == LocationPermission.denied) return;
        }

        final Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );

        final url = Uri.parse('$baseUrl/admin/pedidos/$pedidoId/localizacao');
        await http.patch(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'latitude': position.latitude,
            'longitude': position.longitude,
          }),
        );
      } catch (e) {
        debugPrint('Erro ao enviar coordenadas do GPS: $e');
      }
    });
  }

  void pararEnvio() {
    _timer?.cancel();
    _timer = null;
  }
}