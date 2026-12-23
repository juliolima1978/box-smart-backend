import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'dart:convert';

class AdminFreteScreen extends StatefulWidget {
  final String token;
  final String baseUrl;

  const AdminFreteScreen({
    super.key,
    required this.token,
    this.baseUrl = "http://192.168.15.175:8000",
  });

  @override
  State<AdminFreteScreen> createState() => _AdminFreteScreenState();
}

class _AdminFreteScreenState extends State<AdminFreteScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _taxaPadraoController = TextEditingController();
  final TextEditingController _valorMinimoController = TextEditingController();
  bool _freteGratisHoje = false;

  bool _carregando = true;
  bool _salvando = false;

  final Color _corPrimaria = const Color(0xFF2563EB);
  final Color _corDarkSlate = const Color(0xFF0F172A);

  final NumberFormat _formatoMoeda = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
  );

  @override
  void initState() {
    super.initState();
    _carregarConfiguracoes();
    _taxaPadraoController.addListener(_atualizarPreview);
    _valorMinimoController.addListener(_atualizarPreview);
  }

  @override
  void dispose() {
    _taxaPadraoController.removeListener(_atualizarPreview);
    _valorMinimoController.removeListener(_atualizarPreview);
    _taxaPadraoController.dispose();
    _valorMinimoController.dispose();
    super.dispose();
  }

  void _atualizarPreview() {
    if (mounted) setState(() {});
  }

  // ==========================================
  // LÓGICA DE API (GET & PUT)
  // ==========================================

  Future<void> _carregarConfiguracoes() async {
    setState(() => _carregando = true);
    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/admin/frete/config'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        final dados = json.decode(response.body);
        setState(() {
          _taxaPadraoController.text =
              (dados['taxa_padrao'] as num).toDouble().toStringAsFixed(2);
          _valorMinimoController.text =
              (dados['valor_minimo_frete_gratis'] as num)
                  .toDouble()
                  .toStringAsFixed(2);
          _freteGratisHoje = dados['frete_gratis_hoje'] ?? false;
        });
      } else {
        _exibirSnackBar('Erro ao carregar configurações de frete.',
            isErro: true);
      }
    } catch (e) {
      _exibirSnackBar('Erro de conexão ao carregar frete: $e', isErro: true);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _salvarConfiguracoes() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _salvando = true);

    final double taxa =
    double.parse(_taxaPadraoController.text.replaceAll(',', '.'));
    final double minimo =
    double.parse(_valorMinimoController.text.replaceAll(',', '.'));

    final bodyPayload = json.encode({
      "taxa_padrao": taxa,
      "valor_minimo_frete_gratis": minimo,
      "frete_gratis_hoje": _freteGratisHoje,
    });

    try {
      final response = await http.put(
        Uri.parse('${widget.baseUrl}/admin/frete/config'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: bodyPayload,
      );

      if (response.statusCode == 200) {
        _exibirSnackBar('Regras de entrega atualizadas com sucesso!');
      } else {
        final erro = json.decode(response.body);
        _exibirSnackBar(
            erro['detail'] ?? 'Falha ao salvar regras de entrega.',
            isErro: true);
      }
    } catch (e) {
      _exibirSnackBar('Erro ao conectar ao servidor: $e', isErro: true);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  void _exibirSnackBar(String mensagem, {bool isErro = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor:
        isErro ? const Color(0xFFDC2626) : const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ==========================================
  // BUILD DA TELA ADMIN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final double taxaAtual =
        double.tryParse(_taxaPadraoController.text.replaceAll(',', '.')) ?? 0.0;
    final double minimoAtual =
        double.tryParse(_valorMinimoController.text.replaceAll(',', '.')) ?? 0.0;

    final bool isMobileLayout = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // CABEÇALHO INTERNO INTEGRADO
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
                            'Gestão de Taxa e Frete',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: isMobileLayout ? 16 : 18,
                              color: _corDarkSlate,
                              letterSpacing: -0.3,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: _freteGratisHoje
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _freteGratisHoje
                                    ? const Color(0xFFA7F3D0)
                                    : const Color(0xFFBFDBFE),
                              ),
                            ),
                            child: Text(
                              _freteGratisHoje
                                  ? 'FRETE GRÁTIS ATIVO'
                                  : 'REGRA PADRÃO',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: _freteGratisHoje
                                    ? const Color(0xFF059669)
                                    : const Color(0xFF1D4ED8),
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Configure o valor de entrega padrão, isenção por pedido mínimo e campanhas de frete grátis.',
                        style:
                        TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Recarregar configurações',
                  child: InkWell(
                    onTap: _carregando ? null : _carregarConfiguracoes,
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
                        size: 20,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // CONTEÚDO CENTRALIZADO
          Expanded(
            child: _carregando
                ? Center(
              child: CircularProgressIndicator(color: _corPrimaria),
            )
                : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // CARD 1: PROMOÇÃO HOJE É FRETE GRÁTIS
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: _freteGratisHoje
                                ? const Color(0xFFECFDF5)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _freteGratisHoje
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFE2E8F0),
                              width: _freteGratisHoje ? 1.5 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _corDarkSlate.withValues(
                                    alpha: 0.025),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _freteGratisHoje
                                      ? const Color(0xFFD1FAE5)
                                      : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.card_giftcard_rounded,
                                  color: _freteGratisHoje
                                      ? const Color(0xFF059669)
                                      : const Color(0xFF64748B),
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Campanha "Frete Grátis Hoje"',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5,
                                        color: _corDarkSlate,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _freteGratisHoje
                                          ? 'Ativo: Todos os clientes têm entrega gratuita sem exigência de valor mínimo.'
                                          : 'Desativado: Aplica a taxa padrão e a regra de pedido mínimo configuradas abaixo.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: _freteGratisHoje
                                            ? const Color(0xFF065F46)
                                            : const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Switch(
                                value: _freteGratisHoje,
                                activeThumbColor: Colors.white,
                                activeTrackColor:
                                const Color(0xFF059669),
                                onChanged: (val) {
                                  setState(() => _freteGratisHoje = val);
                                },
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // CARD 2: CONFIGURAÇÕES DE REGRAS PADRÃO
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                color: _corDarkSlate.withValues(
                                    alpha: 0.025),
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
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius:
                                      BorderRadius.circular(10),
                                    ),
                                    child: Icon(Icons.tune_rounded,
                                        color: _corPrimaria, size: 19),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Regras Padrão de Cobrança',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: _corDarkSlate,
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(
                                  height: 28, color: Color(0xFFF1F5F9)),

                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final isCompact =
                                      constraints.maxWidth < 600;

                                  final campoTaxa = TextFormField(
                                    controller: _taxaPadraoController,
                                    keyboardType: const TextInputType
                                        .numberWithOptions(decimal: true),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                          RegExp(
                                              r'^\d*[\.,]?\d{0,2}')),
                                    ],
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                    decoration: InputDecoration(
                                      labelText:
                                      'Taxa Padrão de Entrega (R\$)',
                                      hintText: 'Ex: 7.00',
                                      helperText:
                                      'Valor cobrado em pedidos abaixo do mínimo',
                                      helperStyle: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF94A3B8)),
                                      prefixIcon: const Icon(
                                          Icons.delivery_dining_outlined,
                                          color: Color(0xFF64748B)),
                                      filled: true,
                                      fillColor:
                                      const Color(0xFFF8FAFC),
                                      border: OutlineInputBorder(
                                        borderRadius:
                                        BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                            color: Color(0xFFE2E8F0)),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius:
                                        BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                            color: Color(0xFFE2E8F0)),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius:
                                        BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                            color: _corPrimaria,
                                            width: 1.5),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val == null ||
                                          val.trim().isEmpty) {
                                        return 'Informe a taxa padrão.';
                                      }
                                      if (double.tryParse(
                                          val.replaceAll(',', '.')) ==
                                          null) {
                                        return 'Valor numérico inválido.';
                                      }
                                      return null;
                                    },
                                  );

                                  final campoMinimo = TextFormField(
                                    controller: _valorMinimoController,
                                    keyboardType: const TextInputType
                                        .numberWithOptions(decimal: true),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                          RegExp(
                                              r'^\d*[\.,]?\d{0,2}')),
                                    ],
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                    decoration: InputDecoration(
                                      labelText:
                                      'Valor Mínimo p/ Frete Grátis (R\$)',
                                      hintText: 'Ex: 100.00',
                                      helperText:
                                      'Compras a partir deste valor ganham isenção',
                                      helperStyle: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF94A3B8)),
                                      prefixIcon: const Icon(
                                          Icons
                                              .shopping_cart_checkout_rounded,
                                          color: Color(0xFF64748B)),
                                      filled: true,
                                      fillColor:
                                      const Color(0xFFF8FAFC),
                                      border: OutlineInputBorder(
                                        borderRadius:
                                        BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                            color: Color(0xFFE2E8F0)),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius:
                                        BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                            color: Color(0xFFE2E8F0)),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius:
                                        BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                            color: _corPrimaria,
                                            width: 1.5),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val == null ||
                                          val.trim().isEmpty) {
                                        return 'Informe o valor mínimo para frete grátis.';
                                      }
                                      if (double.tryParse(
                                          val.replaceAll(',', '.')) ==
                                          null) {
                                        return 'Valor numérico inválido.';
                                      }
                                      return null;
                                    },
                                  );

                                  if (isCompact) {
                                    return Column(
                                      children: [
                                        campoTaxa,
                                        const SizedBox(height: 16),
                                        campoMinimo,
                                      ],
                                    );
                                  }

                                  return Row(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: campoTaxa),
                                      const SizedBox(width: 16),
                                      Expanded(child: campoMinimo),
                                    ],
                                  );
                                },
                              ),

                              const SizedBox(height: 20),

                              // SIMULAÇÃO / PREVIEW DA REGRA NO CHECKOUT
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 19,
                                      color: _freteGratisHoje
                                          ? const Color(0xFF059669)
                                          : _corPrimaria,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _freteGratisHoje
                                            ? 'Simulação no App: Todo pedido finalizado hoje terá frete R\$ 0,00 (Grátis).'
                                            : 'Simulação no App: Pedidos abaixo de ${_formatoMoeda.format(minimoAtual)} pagam ${_formatoMoeda.format(taxaAtual)}. A partir de ${_formatoMoeda.format(minimoAtual)}, o frete sai grátis.',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF475569),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        // BOTÃO SALVAR
                        Align(
                          alignment: Alignment.centerRight,
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _corPrimaria,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: _salvando
                                  ? null
                                  : _salvarConfiguracoes,
                              icon: _salvando
                                  ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                                  : const Icon(Icons.save_rounded,
                                  size: 19),
                              label: Text(
                                _salvando
                                    ? 'Salvando...'
                                    : 'Salvar Alterações',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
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
}