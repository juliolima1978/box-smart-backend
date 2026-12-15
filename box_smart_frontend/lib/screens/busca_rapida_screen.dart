import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'produto_detalhe_screen.dart';
import 'cart_screen.dart';
import '../main.dart';

class BuscaRapidaScreen extends StatefulWidget {
  final int clienteId;
  final String token;
  final String baseUrl;
  final Map<int, int> carrinho;
  final Set<int> favoritosIds;
  final List<dynamic> produtosListaGlobal;
  final Function(int)? onMudarAba;

  const BuscaRapidaScreen({
    super.key,
    required this.clienteId,
    required this.token,
    required this.baseUrl,
    required this.carrinho,
    required this.favoritosIds,
    required this.produtosListaGlobal,
    this.onMudarAba,
  });

  @override
  State<BuscaRapidaScreen> createState() => _BuscaRapidaScreenState();
}

class _BuscaRapidaScreenState extends State<BuscaRapidaScreen> {
  final List<TextEditingController> _controllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];

  final List<FocusNode> _focusNodes = [
    FocusNode(),
    FocusNode(),
    FocusNode(),
  ];

  // Armazena os resultados agrupados: { "termo": [produtos...] }
  Map<String, List<dynamic>> _resultadosBusca = {};
  // Guarda metadados extraídos de cada termo (ex: quantidade/peso inferidos)
  Map<String, Map<String, dynamic>> _metadadosTermos = {};
  bool _buscou = false;

  static const List<String> _exemplosPlaceholder = [
    'Ex: 2x Leite integral',
    'Ex: 500g Carne moída',
    'Ex: Pão francês',
    'Ex: 1,5kg Batata',
    'Ex: Arroz 5kg',
    'Ex: Café em pó',
  ];

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  // Normalização de texto sem acentos
  String _normalizarTexto(String texto) {
    const comAcento = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÖØòóôõöøÈÉÊËèéêëÇçÌÍÎÏìíîïÙÚÛÜùúûüÝýÿñ';
    const semAcento = 'AAAAAAaaaaaaOOOOOOooooooEEEEeeeeCcIIIIiiiiUUUUuuuuYyyn';

    String resultado = texto;
    for (int i = 0; i < comAcento.length; i++) {
      resultado = resultado.replaceAll(comAcento[i], semAcento[i]);
    }
    return resultado.toLowerCase().trim();
  }

  // Peso médio unitário em gramas para produtos vendidos por kg mas comprados por unidade
  int? _obterPesoMedioUnitarioGramas(Map<String, dynamic> prod) {
    final num? pesoRaw = (prod['peso_medio_unidade'] ??
        prod['peso_unitario'] ??
        prod['peso_unidade']) as num?;
    if (pesoRaw != null && pesoRaw > 0) {
      return pesoRaw < 10 ? (pesoRaw * 1000).round() : pesoRaw.round();
    }

    final nome = _normalizarTexto((prod['nome'] ?? '').toString());
    if (nome.contains('pao frances')) return 50;
    if (nome.contains('goiaba')) return 350;
    if (nome.contains('melão') || nome.contains('melao')) return 1250;
    if (nome.contains('maca')) return 180;
    if (nome.contains('banana')) return 150;
    if (nome.contains('picanha') || nome.contains('fraldinha') || nome.contains('ancho')) return 1000;
    if (nome.contains('tomate')) return 150;
    if (nome.contains('cebola')) return 150;
    if (nome.contains('batata')) return 180;
    if (nome.contains('laranja')) return 200;
    if (nome.contains('limao')) return 100;
    if (nome.contains('mamao')) return 800;
    if (nome.contains('manga')) return 400;
    if (nome.contains('abacate')) return 450;
    if (nome.contains('cenoura')) return 150;
    if (nome.contains('chuchu')) return 250;
    if (nome.contains('pimentao')) return 180;
    return null;
  }

  // Calcula a quantidade exata (em unidades ou gramas) a inserir no carrinho
  int _calcularQuantidadeInicialCarrinho(
      Map<String, dynamic> prod,
      Map<String, dynamic>? meta,
      ) {
    final bool eVariavelPorPeso = prod['variavel_por_peso'] == true ||
        prod['unidade']?.toString().toLowerCase() == 'kg';
    final int? pesoMedioGramas =
    eVariavelPorPeso ? _obterPesoMedioUnitarioGramas(prod) : null;

    if (meta != null) {
      final int qtdMeta = meta['quantidade'] ?? 1;
      final bool ePeso = meta['ePeso'] == true;

      if (eVariavelPorPeso) {
        if (ePeso) return qtdMeta;
        if (pesoMedioGramas != null) {
          return qtdMeta * pesoMedioGramas;
        }
        return 1000;
      } else {
        return ePeso ? 1 : qtdMeta;
      }
    }

    if (eVariavelPorPeso) {
      return pesoMedioGramas ?? 1000;
    }
    return 1;
  }

  // Extrai quantidade e peso digitados ("2x Leite", "500g Carne", "1.5kg Batata")
  Map<String, dynamic> _extrairQuantidadeETermo(String entrada) {
    String texto = entrada.trim();

    final regexPesoG = RegExp(r'^(\d+)\s*g\b\s*(.*)$', caseSensitive: false);
    final regexPesoKg =
    RegExp(r'^([\d.,]+)\s*kg\b\s*(.*)$', caseSensitive: false);
    final regexQtdX = RegExp(r'^(\d+)\s*x\b\s*(.*)$', caseSensitive: false);
    final regexQtdNum = RegExp(r'^(\d+)\s+(.*)$');

    if (regexPesoG.hasMatch(texto)) {
      final match = regexPesoG.firstMatch(texto)!;
      int gramas = int.tryParse(match.group(1)!) ?? 500;
      return {'termo': match.group(2)!, 'quantidade': gramas, 'ePeso': true};
    } else if (regexPesoKg.hasMatch(texto)) {
      final match = regexPesoKg.firstMatch(texto)!;
      double kg = double.tryParse(match.group(1)!.replaceAll(',', '.')) ?? 1.0;
      return {
        'termo': match.group(2)!,
        'quantidade': (kg * 1000).round(),
        'ePeso': true
      };
    } else if (regexQtdX.hasMatch(texto)) {
      final match = regexQtdX.firstMatch(texto)!;
      int q = int.tryParse(match.group(1)!) ?? 1;
      return {'termo': match.group(2)!, 'quantidade': q, 'ePeso': false};
    } else if (regexQtdNum.hasMatch(texto)) {
      final match = regexQtdNum.firstMatch(texto)!;
      int q = int.tryParse(match.group(1)!) ?? 1;
      return {'termo': match.group(2)!, 'quantidade': q, 'ePeso': false};
    }

    return {'termo': texto, 'quantidade': 1, 'ePeso': false};
  }

  void _adicionarLinha([String valorInicial = '', bool focar = false]) {
    final novoController = TextEditingController(text: valorInicial);
    final novoFocus = FocusNode();

    setState(() {
      _controllers.add(novoController);
      _focusNodes.add(novoFocus);
    });

    if (focar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (novoFocus.canRequestFocus) {
          novoFocus.requestFocus();
        }
      });
    }
  }

  void _removerOuLimparLinha(int index) {
    setState(() {
      if (_controllers.length > 3) {
        _controllers[index].dispose();
        _focusNodes[index].dispose();
        _controllers.removeAt(index);
        _focusNodes.removeAt(index);
      } else {
        _controllers[index].clear();
      }
    });
  }

  void _limparTudo() {
    setState(() {
      for (var c in _controllers) {
        c.dispose();
      }
      for (var f in _focusNodes) {
        f.dispose();
      }
      _controllers.clear();
      _focusNodes.clear();
      for (int i = 0; i < 3; i++) {
        _controllers.add(TextEditingController());
        _focusNodes.add(FocusNode());
      }
      _resultadosBusca = {};
      _metadadosTermos = {};
      _buscou = false;
    });
  }

  // Importar texto colado do WhatsApp ou Bloco de Notas
  Future<void> _mostrarModalColarLista() async {
    final TextEditingController importController = TextEditingController();

    try {
      final clipData = await Clipboard.getData(Clipboard.kTextPlain);
      if (clipData?.text != null && clipData!.text!.trim().isNotEmpty) {
        importController.text = clipData.text!.trim();
      }
    } catch (_) {}

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text(
              'Colar Lista de Compras',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Cole sua lista do WhatsApp ou bloco de notas (um item por linha ou separado por vírgula):',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: importController,
              maxLines: 6,
              autofocus: true,
              decoration: InputDecoration(
                hintText:
                'Ex:\n2x Leite\n500g Carne moída\nPão francês\nFeijão carioca',
                hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade400),
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar',
                      style: TextStyle(color: Colors.grey)),
                ),
                const Spacer(),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaria,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    final texto = importController.text.trim();
                    if (texto.isNotEmpty) {
                      List<String> linhas = texto
                          .split(RegExp(r'[\n,]'))
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();

                      if (linhas.isNotEmpty) {
                        setState(() {
                          for (var c in _controllers) {
                            c.dispose();
                          }
                          for (var f in _focusNodes) {
                            f.dispose();
                          }
                          _controllers.clear();
                          _focusNodes.clear();
                          for (var item in linhas) {
                            _controllers.add(TextEditingController(text: item));
                            _focusNodes.add(FocusNode());
                          }
                        });
                        Navigator.pop(ctx);
                        _executarBusca();
                      }
                    }
                  },
                  child: const Text(
                    'Importar e Buscar',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Carregar lista pré-definida de sugestão
  void _carregarListaPronta(List<String> itens) {
    setState(() {
      for (var c in _controllers) {
        c.dispose();
      }
      for (var f in _focusNodes) {
        f.dispose();
      }
      _controllers.clear();
      _focusNodes.clear();
      for (var item in itens) {
        _controllers.add(TextEditingController(text: item));
        _focusNodes.add(FocusNode());
      }
    });
    _executarBusca();
  }

  void _executarBusca() {
    FocusScope.of(context).unfocus();
    Map<String, List<dynamic>> resultadosTemp = {};
    Map<String, Map<String, dynamic>> metaTemp = {};

    for (var controller in _controllers) {
      String entradaBruta = controller.text.trim();
      if (entradaBruta.isNotEmpty) {
        final infoExtraida = _extrairQuantidadeETermo(entradaBruta);
        String termoLimpo = infoExtraida['termo'];
        String termoNormalizado = _normalizarTexto(termoLimpo);

        List<dynamic> encontrados = widget.produtosListaGlobal.where((prod) {
          String nomeProd = _normalizarTexto((prod['nome'] ?? '').toString());
          String catProd =
          _normalizarTexto((prod['categoria'] ?? '').toString());
          return nomeProd.contains(termoNormalizado) ||
              catProd.contains(termoNormalizado);
        }).toList();

        resultadosTemp[entradaBruta] = encontrados;
        metaTemp[entradaBruta] = infoExtraida;
      }
    }

    setState(() {
      _resultadosBusca = resultadosTemp;
      _metadadosTermos = metaTemp;
      _buscou = true;
    });
  }

  // Adicionar o 1º item encontrado de cada termo ao carrinho
  void _adicionarTodosPrimeirosAoCarrinho() {
    int adicionadosCount = 0;

    setState(() {
      _resultadosBusca.forEach((termoOriginal, produtos) {
        if (produtos.isNotEmpty) {
          final primeiroProd = Map<String, dynamic>.from(produtos.first);
          final int produtoId = primeiroProd['id'];
          final meta = _metadadosTermos[termoOriginal];
          final int quantidadeFinal =
          _calcularQuantidadeInicialCarrinho(primeiroProd, meta);

          widget.carrinho[produtoId] =
              (widget.carrinho[produtoId] ?? 0) + quantidadeFinal;
          adicionadosCount++;
        }
      });
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$adicionadosCount item(ns) adicionado(s) à sacola!'),
        backgroundColor: Colors.green.shade800,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  int get _qtdItensPreenchidos =>
      _controllers.where((c) => c.text.trim().isNotEmpty).length;

  int get _qtdTotalBadge => widget.carrinho.entries.fold<int>(0, (sum, entry) {
    if (entry.value <= 0) return sum;
    final prod = widget.produtosListaGlobal.firstWhere(
          (p) => p['id'].toString() == entry.key.toString(),
      orElse: () => null,
    );
    bool eVariavelPorPeso = false;
    if (prod != null) {
      eVariavelPorPeso = prod['variavel_por_peso'] == true ||
          prod['unidade']?.toString().toLowerCase() == 'kg';
    } else if (entry.value > 50) {
      eVariavelPorPeso = true;
    }
    return sum + (eVariavelPorPeso ? 1 : entry.value);
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 19, color: Colors.black87),
          onPressed: () {
            if (widget.onMudarAba != null) {
              widget.onMudarAba!(0);
            } else if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lista Rápida',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            Text(
              'Busque vários itens de uma só vez',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _mostrarModalColarLista,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaria,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primariaMuitoClara,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Colar lista',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaria,
                ),
              ),
            ),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_bag_outlined,
                    color: Colors.black87, size: 22),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CartScreen(
                        clienteId: widget.clienteId,
                        token: widget.token,
                        carrinho: widget.carrinho,
                        produtos: widget.produtosListaGlobal,
                        clienteNome: 'Cliente',
                        onLimparCarrinho: () =>
                            setState(() => widget.carrinho.clear()),
                      ),
                    ),
                  ).then((_) => setState(() {}));
                },
              ),
              if (_qtdTotalBadge > 0)
                Positioned(
                  right: 7,
                  top: 7,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints:
                    const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '$_qtdTotalBadge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // SUGESTÕES RÁPIDAS EM CARROSSEL HORIZONTAL
            Row(
              children: [
                Text(
                  'Listas prontas:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildChipSugestao(
                          emoji: '🥩',
                          label: 'Churrasco',
                          itens: const [
                            'Carne',
                            'Cerveja',
                            'Carvão',
                            'Pão de alho',
                            'Sal grosso'
                          ],
                        ),
                        const SizedBox(width: 8),
                        _buildChipSugestao(
                          emoji: '☕',
                          label: 'Café da Manhã',
                          itens: const [
                            'Leite',
                            'Café',
                            'Pão',
                            'Manteiga',
                            'Queijo'
                          ],
                        ),
                        const SizedBox(width: 8),
                        _buildChipSugestao(
                          emoji: '🧹',
                          label: 'Limpeza',
                          itens: const [
                            'Detergente',
                            'Sabão em pó',
                            'Desinfetante',
                            'Papel higiênico'
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // BLOCO DE NOTAS DE ITENS
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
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
                      const Text(
                        'Seus itens',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_qtdItensPreenchidos > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primariaMuitoClara,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$_qtdItensPreenchidos ${_qtdItensPreenchidos == 1 ? 'item' : 'itens'}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaria,
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (_qtdItensPreenchidos > 0 || _buscou)
                        InkWell(
                          onTap: _limparTudo,
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            child: Text(
                              'Limpar',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // LINHAS NUMERADAS DINÂMICAS
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _controllers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final controller = _controllers[index];
                      final temTexto = controller.text.trim().isNotEmpty;
                      final placeholder = _exemplosPlaceholder[
                      index % _exemplosPlaceholder.length];

                      return Container(
                        height: 44,
                        padding: const EdgeInsets.only(left: 10, right: 6),
                        decoration: BoxDecoration(
                          color: temTexto
                              ? Colors.green.shade50.withOpacity(0.45)
                              : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: temTexto
                                ? Colors.green.shade300
                                : Colors.grey.shade200,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: temTexto
                                    ? AppColors.primaria
                                    : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: temTexto
                                      ? Colors.white
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: controller,
                                focusNode: _focusNodes[index],
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                ),
                                onChanged: (val) {
                                  if (index == _controllers.length - 1 &&
                                      val.trim().isNotEmpty) {
                                    _adicionarLinha();
                                  } else {
                                    setState(() {});
                                  }
                                },
                                onSubmitted: (_) {
                                  if (index + 1 < _focusNodes.length) {
                                    _focusNodes[index + 1].requestFocus();
                                  } else {
                                    _executarBusca();
                                  }
                                },
                                decoration: InputDecoration(
                                  hintText: placeholder,
                                  hintStyle: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.grey.shade400,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding:
                                  const EdgeInsets.symmetric(vertical: 10),
                                ),
                              ),
                            ),
                            if (temTexto || _controllers.length > 3)
                              InkWell(
                                onTap: () => _removerOuLimparLinha(index),
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.close,
                                    size: 16,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  // RODAPÉ DO CARD: + ADICIONAR LINHA & BUSCAR TUDO
                  Row(
                    children: [
                      InkWell(
                        onTap: () => _adicionarLinha('', true),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 8),
                          child: Row(
                            children: const [
                              Icon(Icons.add,
                                  size: 17, color: AppColors.primaria),
                              SizedBox(width: 4),
                              Text(
                                'Nova linha',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.primaria,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaria,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                              elevation: 0,
                            ),
                            onPressed: _executarBusca,
                            icon: const Icon(Icons.search_rounded,
                                size: 18, color: Colors.white),
                            label: Text(
                              _qtdItensPreenchidos > 0
                                  ? 'Buscar $_qtdItensPreenchidos ${_qtdItensPreenchidos == 1 ? 'item' : 'itens'}'
                                  : 'Buscar Tudo',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ESTADO INICIAL (DICA ÚTIL) OU RESULTADOS
            if (!_buscou)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle_outline,
                            size: 16, color: AppColors.primaria),
                        const SizedBox(width: 6),
                        Text(
                          'Dica: informe quantidades direto no texto',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildTagExemplo('2x Leite'),
                        _buildTagExemplo('500g Carne moída'),
                        _buildTagExemplo('1,5kg Tomate'),
                        _buildTagExemplo('3 Pão francês'),
                      ],
                    ),
                  ],
                ),
              )
            else if (_resultadosBusca.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: const Text(
                  'Digite pelo menos um item acima para pesquisar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.add, color: Colors.white, size: 20),
                      label: const Text(
                        'Adicionar 1º de cada item à sacola',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      onPressed: _adicionarTodosPrimeirosAoCarrinho,
                    ),
                  ),
                  const SizedBox(height: 14),

                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _resultadosBusca.length,
                    itemBuilder: (context, index) {
                      String termoPesquisado =
                      _resultadosBusca.keys.elementAt(index);
                      List<dynamic> produtos =
                      _resultadosBusca[termoPesquisado]!;
                      final meta = _metadadosTermos[termoPesquisado];

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 8.0, horizontal: 2.0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '"$termoPesquisado" (${produtos.length})',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (meta != null &&
                                    (meta['quantidade'] > 1 ||
                                        meta['ePeso'] == true))
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      meta['ePeso']
                                          ? 'Qtd: ${meta['quantidade']}g'
                                          : 'Qtd: ${meta['quantidade']}x',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          produtos.isEmpty
                              ? Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border:
                              Border.all(color: Colors.grey.shade200),
                            ),
                            child: const Text(
                              'Nenhum produto encontrado para este item.',
                              style: TextStyle(
                                  color: Colors.grey, fontSize: 12),
                            ),
                          )
                              : SizedBox(
                            height: 255,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: produtos.length,
                              itemBuilder: (context, prodIndex) {
                                return Container(
                                  width: 158,
                                  margin: const EdgeInsets.only(
                                      right: 10, bottom: 8),
                                  child: _buildCardProduto(
                                      produtos[prodIndex],
                                      prodIndex,
                                      meta),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      );
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChipSugestao({
    required String emoji,
    required String label,
    required List<String> itens,
  }) {
    return InkWell(
      onTap: () => _carregarListaPronta(itens),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagExemplo(String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }

  Widget _buildCardProduto(
      Map<String, dynamic> prod, int index, Map<String, dynamic>? meta) {
    final double precoNormal =
        double.tryParse(prod['preco'].toString().replaceAll(',', '.')) ?? 0.0;
    final int produtoId = prod['id'] ?? index;
    final int quantidadeNoCarrinho = widget.carrinho[produtoId] ?? 0;

    final bool eVariavelPorPeso = prod['variavel_por_peso'] == true ||
        prod['unidade']?.toString().toLowerCase() == 'kg';
    final int? pesoMedioGramas =
    eVariavelPorPeso ? _obterPesoMedioUnitarioGramas(prod) : null;
    final bool vendaPorUnidadeEstimada =
        eVariavelPorPeso && pesoMedioGramas != null;
    final int unidadesNoCarrinho = vendaPorUnidadeEstimada
        ? (quantidadeNoCarrinho / pesoMedioGramas).round().clamp(1, 999)
        : quantidadeNoCarrinho;
    final int passoAjuste =
    vendaPorUnidadeEstimada ? pesoMedioGramas : (eVariavelPorPeso ? 250 : 1);

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProdutoDetalheScreen(
              clienteId: widget.clienteId,
              token: widget.token,
              favoritosIds: widget.favoritosIds,
              produto: prod,
              carrinho: widget.carrinho,
              produtosListaGlobal: widget.produtosListaGlobal,
            ),
          ),
        ).then((_) => setState(() {}));
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Center(
                child: SizedBox(
                  height: 88,
                  child: prod['imagem_url'] != null &&
                      prod['imagem_url'].toString().startsWith('http')
                      ? Image.network(
                    prod['imagem_url'],
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.shopping_bag,
                      size: 40,
                      color: Colors.grey,
                    ),
                  )
                      : const Icon(Icons.shopping_bag,
                      size: 40, color: Colors.grey),
                ),
              ),
              Text(
                prod['nome'] ?? '',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'R\$',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.black87,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    precoNormal.toStringAsFixed(2).replaceAll('.', ','),
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.black87,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (eVariavelPorPeso)
                    const Text('/kg',
                        style: TextStyle(fontSize: 10, color: Colors.grey)),
                ],
              ),
              SizedBox(
                width: double.infinity,
                height: 32,
                child: quantidadeNoCarrinho == 0
                    ? ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaria,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () {
                    setState(() {
                      widget.carrinho[produtoId] =
                          _calcularQuantidadeInicialCarrinho(prod, meta);
                    });
                  },
                  child: const Text(
                    'Adicionar',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
                    : Container(
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.primaria),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.remove,
                            size: 15, color: AppColors.primaria),
                        onPressed: () {
                          setState(() {
                            if (quantidadeNoCarrinho > passoAjuste) {
                              widget.carrinho[produtoId] =
                                  quantidadeNoCarrinho - passoAjuste;
                            } else {
                              widget.carrinho.remove(produtoId);
                            }
                          });
                        },
                      ),
                      Text(
                        vendaPorUnidadeEstimada
                            ? '$unidadesNoCarrinho un'
                            : (eVariavelPorPeso
                            ? '${(quantidadeNoCarrinho / 1000.0).toStringAsFixed(2).replaceAll('.', ',')}kg'
                            : '$quantidadeNoCarrinho'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaria,
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.add,
                            size: 15, color: AppColors.primaria),
                        onPressed: () {
                          setState(() {
                            widget.carrinho[produtoId] =
                                quantidadeNoCarrinho + passoAjuste;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
