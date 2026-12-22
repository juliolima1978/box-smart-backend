import 'zoom_imagem_produto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class SeparacaoChecklistScreen extends StatefulWidget {
  final Map<String, dynamic> pedido;
  final String baseUrl;
  final String token;

  const SeparacaoChecklistScreen({
    super.key,
    required this.pedido,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<SeparacaoChecklistScreen> createState() =>
      _SeparacaoChecklistScreenState();
}

class _SeparacaoChecklistScreenState extends State<SeparacaoChecklistScreen> {
  late List<dynamic> _itens;
  bool _isLoading = false;
  late bool _isJaSeparado;

  @override
  void initState() {
    super.initState();

    final statusAtual =
    (widget.pedido['status'] ?? '').toString().toLowerCase();
    _isJaSeparado = statusAtual == 'separado' ||
        statusAtual == 'saiu_para_entrega' ||
        statusAtual == 'entregue' ||
        statusAtual == 'concluido';

    _itens = List.from(widget.pedido['itens'] ?? []).map((item) {
      return {
        ...item,
        'separado': _isJaSeparado ? true : false,
      };
    }).toList();

    if (!_isJaSeparado) {
      _atualizarStatusNaApi('em_separacao');
    }
  }

  // ==========================================
  // ⚖️ FORMATAÇÃO INTELIGENTE DE PESO E UNIDADE
  // ==========================================
  String _formatarNumeroLimpo(double valor) {
    if (valor % 1 == 0) {
      return valor.toInt().toString();
    }
    return valor
        .toStringAsFixed(3)
        .replaceAll(RegExp(r'0*$'), '')
        .replaceAll(RegExp(r'\.$'), '')
        .replaceAll('.', ',');
  }

  double? _estimarPesoMedioPorNome(String nomeProduto) {
    final nome = nomeProduto.toLowerCase();
    if (nome.contains('goiaba')) return 0.35;
    if (nome.contains('melão') || nome.contains('melao')) return 1.25;
    if (nome.contains('maçã') || nome.contains('maca')) return 0.18;
    if (nome.contains('pão francês') || nome.contains('pao frances')) return 0.05;
    if (nome.contains('banana')) return 0.15;
    if (nome.contains('tomate')) return 0.15;
    if (nome.contains('cebola')) return 0.15;
    if (nome.contains('batata')) return 0.18;
    if (nome.contains('laranja')) return 0.20;
    if (nome.contains('limão') || nome.contains('limao')) return 0.10;
    if (nome.contains('mamão') || nome.contains('mamao')) return 0.80;
    if (nome.contains('manga')) return 0.40;
    if (nome.contains('abacate')) return 0.45;
    if (nome.contains('cenoura')) return 0.15;
    if (nome.contains('chuchu')) return 0.25;
    if (nome.contains('pimentão') || nome.contains('pimentao')) return 0.18;
    return null;
  }

  Map<String, dynamic> _descreverQuantidadeItem(Map<String, dynamic> item) {
    final double quantidade = (item['quantidade'] as num?)?.toDouble() ?? 1.0;
    final String unidade = (item['unidade'] ?? item['produto_unidade'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    final num? unidadesRaw = (item['unidades'] ??
        item['quantidade_unidades'] ??
        item['qtd_unidades']) as num?;
    final num? pesoMedioRaw = (item['peso_medio_unidade'] ??
        item['peso_unitario'] ??
        item['peso_unidade']) as num?;

    final double? pesoMedioEfetivo = pesoMedioRaw != null && pesoMedioRaw > 0
        ? pesoMedioRaw.toDouble()
        : _estimarPesoMedioPorNome(
      (item['nome'] ?? item['produto_nome'] ?? '').toString(),
    );

    final num? pesoEstimadoRaw =
    (item['peso_estimado'] ?? item['peso_total']) as num?;

    final bool ehPesavel = unidade == 'kg' ||
        unidade == 'g' ||
        unidade == 'gr' ||
        item['pesavel'] == true ||
        item['venda_por_peso'] == true ||
        (quantidade % 1 != 0);

    if (unidadesRaw != null && unidadesRaw > 0) {
      final int un = unidadesRaw.toInt();
      final double pesoKg = pesoEstimadoRaw?.toDouble() ?? quantidade;
      final String pesoStr = _formatarNumeroLimpo(pesoKg);
      return {
        'textoPrincipal': '$un un (~$pesoStr kg)',
        'ehPesavel': true,
      };
    }

    if (ehPesavel && pesoMedioEfetivo != null && pesoMedioEfetivo > 0) {
      final int unEstimada = (quantidade / pesoMedioEfetivo).round();
      final String pesoStr = _formatarNumeroLimpo(quantidade);
      if (unEstimada >= 1) {
        return {
          'textoPrincipal': '$unEstimada un (~$pesoStr kg)',
          'ehPesavel': true,
        };
      }
    }

    if (ehPesavel) {
      final String sufixo = (unidade == 'g' || unidade == 'gr') ? 'g' : 'kg';
      final String pesoStr = _formatarNumeroLimpo(quantidade);
      return {
        'textoPrincipal': '$pesoStr $sufixo',
        'ehPesavel': true,
      };
    }

    final String qtdStr = _formatarNumeroLimpo(quantidade);
    return {
      'textoPrincipal': '$qtdStr un',
      'ehPesavel': false,
    };
  }

  Future<void> _atualizarStatusNaApi(String novoStatus) async {
    final int pedidoId = widget.pedido['id'];
    try {
      await http.patch(
        Uri.parse('${widget.baseUrl}/admin/pedidos/$pedidoId/status/'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'status': novoStatus}),
      );
    } catch (e) {
      debugPrint('Erro ao atualizar status na API: $e');
    }
  }

  bool get _todosSeparados {
    if (_itens.isEmpty) return false;
    return _itens.every((item) => item['separado'] == true);
  }

  Future<void> _concluirSeparacao() async {
    if (!_todosSeparados) return;

    setState(() => _isLoading = true);
    await _atualizarStatusNaApi('separado');
    setState(() => _isLoading = false);

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final int pedidoId = widget.pedido['id'] ?? 0;
    final cliente = widget.pedido['cliente'] ?? {};

    final String opcaoSubstituicao =
    (widget.pedido['opcao_substituicao'] ?? 'reembolso').toString();
    final bool desejaCpfNota = widget.pedido['deseja_cpf_nota'] == true;
    final String tipoEntrega =
    (widget.pedido['tipo_entrega'] ?? 'retirada').toString();
    final String enderecoEntrega =
        widget.pedido['endereco_entrega'] ?? 'Retirada no Box Smart';
    final String formaPagamento =
    (widget.pedido['forma_pagamento'] ?? 'pix').toString();
    final double trocoPara =
        (widget.pedido['troco_para'] as num?)?.toDouble() ?? 0.0;
    final String? cupomCodigo = widget.pedido['cupom_codigo'];
    final double descontoCupom =
        (widget.pedido['valor_desconto_cupom'] as num?)?.toDouble() ?? 0.0;

    final int separadosCount =
        _itens.where((i) => i['separado'] == true).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Checklist do Pedido #$pedidoId',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        backgroundColor: const Color(0xFF0F172A),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(color: Color(0xFF2563EB)),
      )
          : Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              // CARD DE INSTRUÇÕES DO CLIENTE
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A)
                          .withValues(alpha: 0.025),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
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
                            'Cliente: ${cliente['nome'] ?? widget.pedido['cliente_nome'] ?? 'Cliente'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        Text(
                          'Tel: ${cliente['telefone'] ?? 'Não inf.'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 18, color: Color(0xFFE2E8F0)),
                    Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      children: [
                        _buildInfoChip(
                          Icons.swap_horiz_rounded,
                          'Falta: ${opcaoSubstituicao == 'similar' ? 'Substituir por similar' : 'Reembolso'}',
                          opcaoSubstituicao == 'similar'
                              ? const Color(0xFFD97706)
                              : const Color(0xFF1D4ED8),
                        ),
                        _buildInfoChip(
                          Icons.badge_outlined,
                          'CPF na Nota: ${desejaCpfNota ? 'SIM (${cliente['cpf'] ?? 'Cadastrado'})' : 'NÃO'}',
                          desejaCpfNota
                              ? const Color(0xFF059669)
                              : const Color(0xFF64748B),
                        ),
                        _buildInfoChip(
                          Icons.payment_rounded,
                          '${formaPagamento.toUpperCase()}${trocoPara > 0 ? " (Troco p/ R\$ ${trocoPara.toStringAsFixed(2).replaceAll('.', ',')})" : ""}',
                          const Color(0xFF0F766E),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          tipoEntrega == 'delivery'
                              ? Icons.delivery_dining_rounded
                              : Icons.storefront_rounded,
                          size: 16,
                          color: const Color(0xFF2563EB),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${tipoEntrega.toUpperCase()} • $enderecoEntrega',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF334155),
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (cupomCodigo != null &&
                        cupomCodigo.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _buildInfoChip(
                        Icons.local_offer_rounded,
                        'Cupom: $cupomCodigo (-R\$ ${descontoCupom.toStringAsFixed(2).replaceAll('.', ',')})',
                        const Color(0xFF059669),
                      ),
                    ],
                  ],
                ),
              ),

              // CABEÇALHO DA LISTA DE ITENS
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'ITENS PARA SEPARAR',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      '$separadosCount/${_itens.length} conferidos',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
              ),

              // LISTA DE ITENS
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: _itens.length,
                  itemBuilder: (context, index) {
                    final itemMap =
                    Map<String, dynamic>.from(_itens[index] as Map);
                    final String nomeProduto = itemMap['nome'] ??
                        itemMap['produto_nome'] ??
                        'Produto';
                    final bool separado = itemMap['separado'] ?? false;

                    // ⚖️ Quantidade / Peso formatado
                    final infoQtd = _descreverQuantidadeItem(itemMap);
                    final String textoQuantidade =
                    infoQtd['textoPrincipal'];
                    final bool ehPesavel = infoQtd['ehPesavel'] == true;

                    // 🥩 Corte do Açougue
                    final String observacaoCorte =
                    (itemMap['observacao_corte'] ??
                        itemMap['observacao'] ??
                        itemMap['corte'] ??
                        '')
                        .toString()
                        .trim();
                    final String? imagemUrl = (itemMap['imagem_url'] ??
                            itemMap['produto_imagem'] ??
                            itemMap['foto_url'])
                        ?.toString();
                    final String subtituloZoom = observacaoCorte.isNotEmpty
                        ? '$textoQuantidade - CORTE: ${observacaoCorte.toUpperCase()}'
                        : textoQuantidade;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: separado
                            ? const Color(0xFFF0FDF4)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: separado
                              ? const Color(0xFFBBF7D0)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: CheckboxListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        controlAffinity: ListTileControlAffinity.trailing,
                        secondary: MiniaturaProdutoZoom(
                          imagemUrl: imagemUrl,
                          nomeProduto: nomeProduto,
                          subtitulo: subtituloZoom,
                        ),
                        title: Text(
                          nomeProduto,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            decoration: separado
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                            color: separado
                                ? const Color(0xFF64748B)
                                : const Color(0xFF0F172A),
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 6),
                            // SELO DE QUANTIDADE / PESO
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: ehPesavel
                                    ? const Color(0xFFFFF7ED)
                                    : const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: ehPesavel
                                      ? const Color(0xFFFED7AA)
                                      : const Color(0xFFBFDBFE),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    ehPesavel
                                        ? Icons.scale_rounded
                                        : Icons.shopping_bag_outlined,
                                    size: 13,
                                    color: ehPesavel
                                        ? const Color(0xFFC2410C)
                                        : const Color(0xFF1D4ED8),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    textoQuantidade,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: ehPesavel
                                          ? const Color(0xFF9A3412)
                                          : const Color(0xFF1E40AF),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // 🥩 SELO DE CORTE DO AÇOUGUE
                            if (observacaoCorte.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: const Color(0xFFFCA5A5)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.content_cut_rounded,
                                        size: 13,
                                        color: Color(0xFFDC2626)),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        'CORTE: ${observacaoCorte.toUpperCase()}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF991B1B),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        value: separado,
                        activeColor: const Color(0xFF059669),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5)),
                        onChanged: _isJaSeparado
                            ? null
                            : (bool? valor) {
                          setState(() {
                            _itens[index]['separado'] =
                                valor ?? false;
                          });
                        },
                      ),
                    );
                  },
                ),
              ),

              // RODAPÉ COM BOTÃO DE CONCLUSÃO
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border:
                  Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: _isJaSeparado
                        ? ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF334155),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Voltar',
                        style:
                        TextStyle(fontWeight: FontWeight.w800),
                      ),
                    )
                        : ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _todosSeparados
                            ? const Color(0xFF059669)
                            : const Color(0xFFE2E8F0),
                        foregroundColor: _todosSeparados
                            ? Colors.white
                            : const Color(0xFF64748B),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(10)),
                      ),
                      onPressed: _todosSeparados
                          ? _concluirSeparacao
                          : null,
                      icon: Icon(
                        _todosSeparados
                            ? Icons.check_circle_rounded
                            : Icons.checklist_rounded,
                        size: 20,
                      ),
                      label: Text(
                        _todosSeparados
                            ? 'FINALIZAR E MARCAR COMO SEPARADO'
                            : 'MARQUE TODOS OS ITENS PARA FINALIZAR',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String texto, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: cor),
          const SizedBox(width: 5),
          Text(
            texto,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: cor,
            ),
          ),
        ],
      ),
    );
  }
}
