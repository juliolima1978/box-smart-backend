import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../main.dart';
import '../widgets/produto_card.dart';

class ProdutoDetalheScreen extends StatefulWidget {
  final int clienteId;
  final String token;
  final Set<int> favoritosIds;
  final Map<String, dynamic> produto;
  final Map<int, int> carrinho;
  final List<dynamic> produtosListaGlobal;

  const ProdutoDetalheScreen({
    super.key,
    required this.clienteId,
    required this.token,
    required this.favoritosIds,
    required this.produto,
    required this.carrinho,
    required this.produtosListaGlobal,
  });

  @override
  State<ProdutoDetalheScreen> createState() => _ProdutoDetalheScreenState();
}

class _ProdutoDetalheScreenState extends State<ProdutoDetalheScreen> {
  final String baseUrl = "https://box-smart-backend.onrender.com";

  // 1. O produto recebido via navegação (widget.produto) tem prioridade sobre a lista global
  Map<String, dynamic> get _produtoCompleto {
    final Map<String, dynamic> prodMap = {};

    if (widget.produtosListaGlobal.isNotEmpty) {
      final idBusca =
          widget.produto['id']?.toString() ??
              widget.produto['codigo']?.toString();
      if (idBusca != null) {
        final completo = widget.produtosListaGlobal.firstWhere((p) {
          if (p is! Map) return false;
          final idGlobal = p['id']?.toString() ?? p['codigo']?.toString();
          return idGlobal == idBusca;
        }, orElse: () => null);
        if (completo != null && completo is Map<String, dynamic>) {
          prodMap.addAll(completo);
        }
      }
    }

    prodMap.addAll(Map<String, dynamic>.from(widget.produto));
    return prodMap;
  }

  int get _produtoId {
    final prod = _produtoCompleto;
    final dynamic rawId = prod['id'] ?? prod['codigo'];
    return int.tryParse(rawId.toString()) ??
        (rawId is int ? rawId : widget.produto.hashCode);
  }

  // 2. Detecção de peso variável
  bool get _eVariavelPorPeso {
    final prod = _produtoCompleto;
    final String nome = (prod['nome'] ?? '').toString().toLowerCase();
    final String un = (prod['unidade'] ?? prod['unidade_medida'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    final dynamic varPeso =
        prod['variavel_por_peso'] ??
            prod['peso_variavel'] ??
            prod['fracionado'] ??
            prod['pesavel'];
    if (varPeso == true ||
        varPeso == 1 ||
        varPeso.toString().toLowerCase() == 'true') {
      return true;
    }

    if (['kg', 'quilo', 'quilos', 'g', 'gramas'].contains(un) ||
        un.startsWith('kg')) {
      return true;
    }

    return nome.contains('patinho') ||
        nome.contains('alcatra') ||
        nome.contains('contra') ||
        nome.contains('moída') ||
        nome.contains('carne') ||
        nome.contains('frango') ||
        nome.contains('queijo') ||
        nome.contains('presunto') ||
        nome.contains('banana') ||
        nome.contains('maçã') ||
        nome.contains('maca') ||
        nome.contains('laranja') ||
        nome.contains('tomate') ||
        nome.contains('batata') ||
        nome.contains('cebola') ||
        nome.contains('mamão') ||
        nome.contains('mamao') ||
        nome.contains('manga') ||
        nome.contains('limão') ||
        nome.contains('limao') ||
        nome.contains('francês') ||
        nome.contains('abacate') ||
        nome.contains('goiaba') ||
        nome.contains('pera') ||
        nome.contains('pêra') ||
        nome.contains('cenoura') ||
        nome.contains('chuchu') ||
        nome.contains('pimentão') ||
        nome.contains('pimentao') ||
        nome.contains('kg');
  }

  /// Peso médio unitário em gramas para hortifrúti vendido por unidade
  int? get _pesoMedioUnitarioGramas {
    if (!_eVariavelPorPeso) return null;
    final prod = _produtoCompleto;

    final dynamic pesoDb =
        prod['peso_medio_gramas'] ?? prod['peso_unitario_gramas'];
    if (pesoDb != null) {
      final int? parsed = int.tryParse(pesoDb.toString());
      if (parsed != null && parsed > 0) return parsed;
    }

    final String nome = (prod['nome'] ?? '').toString().toLowerCase();
    if (nome.contains('banana')) return 150;
    if (nome.contains('goiaba')) return 350;
    if (nome.contains('francês')) return 50;
    if (nome.contains('maçã') || nome.contains('maca')) return 180;
    if (nome.contains('laranja')) return 200;
    if (nome.contains('tomate')) return 150;
    if (nome.contains('batata')) return 180;
    if (nome.contains('cebola')) return 160;
    if (nome.contains('limão') || nome.contains('limao')) return 100;
    if (nome.contains('manga')) return 350;
    if (nome.contains('mamão') || nome.contains('mamao')) return 600;
    if (nome.contains('abacate')) return 450;
    if (nome.contains('pera') || nome.contains('pêra')) return 180;
    if (nome.contains('cenoura')) return 150;
    if (nome.contains('chuchu')) return 250;
    if (nome.contains('pimentão') || nome.contains('pimentao')) return 160;

    return null;
  }

  int get _quantidadeNoCarrinho => widget.carrinho[_produtoId] ?? 0;

  void _alterarQuantidade(int novaQuantidade) {
    setState(() {
      if (novaQuantidade <= 0) {
        widget.carrinho.remove(_produtoId);
      } else {
        widget.carrinho[_produtoId] = novaQuantidade;
      }
    });
  }

  Widget _buildIconeInfoDart({double tamanho = 18}) {
    return Container(
      width: tamanho,
      height: tamanho,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primaria, width: 1.5),
      ),
      child: Text(
        'i',
        style: TextStyle(
          fontSize: tamanho * 0.62,
          fontWeight: FontWeight.w900,
          color: AppColors.primaria,
          height: 1.0,
        ),
      ),
    );
  }

  void _mostrarExplicacaoPesoMedio({
    required String nomeProduto,
    required int pesoMedioGramas,
    required double precoKg,
    required double precoUnidadeEstimado,
  }) {
    final String precoKgFmt = precoKg.toStringAsFixed(2).replaceAll('.', ',');
    final String precoUnFmt =
    precoUnidadeEstimado.toStringAsFixed(2).replaceAll('.', ',');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              _buildIconeInfoDart(tamanho: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Cálculo por Peso Médio',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nomeProduto,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Este item é comercializado por quilo (R\$ $precoKgFmt/kg). Para facilitar a sua compra por unidade, calculamos o valor estimado de R\$ $precoUnFmt considerando um peso médio de ${pesoMedioGramas}g por unidade.',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black87,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: const Text(
                  'Como o peso natural de frutas e legumes varia na pesagem da balança, o valor final ou a quantidade de unidades separadas poderá sofrer pequeno ajuste no pedido.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.black87,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaria,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Entendi',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // 3. Modal de seleção customizada de peso (para itens vendidos em kg)
  void _abrirModalPeso() {
    final prod = _produtoCompleto;
    int gramasAtuais = _quantidadeNoCarrinho > 0 ? _quantidadeNoCarrinho : 250;
    double kgInicial = gramasAtuais / 1000.0;

    final TextEditingController pesoController = TextEditingController(
      text: kgInicial.toStringAsFixed(3).replaceAll('.', ','),
    );

    showDialog(
      context: context,
      builder: (modalContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(Icons.scale_rounded, color: AppColors.primaria),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Selecionar Peso: ${prod['nome'] ?? ''}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 300,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Informe a quantidade em Quilogramas (kg):',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pesoController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Peso (ex: 0,500 para 500g)',
                      border: OutlineInputBorder(),
                      suffixText: 'kg',
                    ),
                    autofocus: true,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Sugestões rápidas:',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _botaoSugestao('250g', 0.25, pesoController),
                      _botaoSugestao('500g', 0.50, pesoController),
                      _botaoSugestao('1 kg', 1.00, pesoController),
                      _botaoSugestao('1,5 kg', 1.50, pesoController),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(modalContext),
              child: const Text(
                'Cancelar',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaria,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () {
                final double? pesoKg = double.tryParse(
                  pesoController.text.replaceAll(',', '.'),
                );
                if (pesoKg == null || pesoKg <= 0) return;

                final int gramas = (pesoKg * 1000).round();
                _alterarQuantidade(gramas);
                Navigator.pop(modalContext);
              },
              child: const Text(
                'Confirmar Peso',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildQuemViuTambemViu() {
    final recomendacoes = widget.produtosListaGlobal
        .where((p) {
      if (p is! Map) return false;

      final idStr = p['id']?.toString() ?? p['codigo']?.toString();
      if (idStr == _produtoId.toString()) return false;

      final String imgUrl =
          p['imagem_url']?.toString().toLowerCase() ?? '';
      if (imgUrl.contains('seu-storage.com.br') ||
          imgUrl.contains('seustorage')) {
        return false;
      }

      final dynamic rawEstoque =
          p['estoque'] ?? p['qtd_estoque'] ?? p['quantidade_estoque'];
      if (rawEstoque != null) {
        final double? estoqueNum = double.tryParse(
          rawEstoque.toString().replaceAll(',', '.'),
        );
        if (estoqueNum != null && estoqueNum <= 0) {
          return false;
        }
      }

      return true;
    })
        .take(10)
        .toList();

    if (recomendacoes.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Text(
            'Quem viu este item, também viu',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ),
        SizedBox(
          height: 300,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: recomendacoes.length,
            itemBuilder: (context, index) {
              final prodRelacionado = recomendacoes[index];

              return Container(
                width: 200,
                margin: const EdgeInsets.only(right: 12, bottom: 6),
                child: ProdutoCard(
                  produto: prodRelacionado,
                  carrinho: widget.carrinho,
                  favoritosIds: widget.favoritosIds,
                  produtosListaGlobal: widget.produtosListaGlobal,
                  onCarrinhoAlterado: () => setState(() {}),
                  onToggleFavorito: (id) {
                    setState(() {
                      if (widget.favoritosIds.contains(id)) {
                        widget.favoritosIds.remove(id);
                      } else {
                        widget.favoritosIds.add(id);
                      }
                    });
                  },
                  onTapDetalhes: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProdutoDetalheScreen(
                          clienteId: widget.clienteId,
                          token: widget.token,
                          favoritosIds: widget.favoritosIds,
                          produto: prodRelacionado,
                          carrinho: widget.carrinho,
                          produtosListaGlobal: widget.produtosListaGlobal,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _botaoSugestao(
      String texto,
      double pesoKg,
      TextEditingController controller,
      ) {
    return InkWell(
      onTap: () {
        controller.text = pesoKg.toStringAsFixed(3).replaceAll('.', ',');
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Text(
          texto,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prod = _produtoCompleto;
    final bool pesavel = _eVariavelPorPeso;
    final int? pesoMedioGramas = _pesoMedioUnitarioGramas;
    final bool vendaPorUnidadeEstimada = pesavel && pesoMedioGramas != null;

    // Captura inteligente de Preço Normal vs Preço Clube
    final double precoNormal =
        double.tryParse(prod['preco'].toString().replaceAll(',', '.')) ?? 0.0;
    final dynamic precoClubeRaw = prod['preco_clube'];
    final double precoClube = precoClubeRaw != null
        ? (double.tryParse(precoClubeRaw.toString().replaceAll(',', '.')) ??
        0.0)
        : 0.0;
    final bool temPrecoClube = precoClube > 0 && precoClube < precoNormal;

    // Cálculos unitários para hortifrúti
    final double fatorUnidade = vendaPorUnidadeEstimada
        ? (pesoMedioGramas / 1000.0)
        : 1.0;
    final double precoNormalExibido = precoNormal * fatorUnidade;
    final double precoClubeExibido = precoClube * fatorUnidade;
    final double precoKgReferencia = temPrecoClube ? precoClube : precoNormal;
    final double precoUnidadeReferencia = temPrecoClube
        ? precoClubeExibido
        : precoNormalExibido;

    final int unidadesNoCarrinho = vendaPorUnidadeEstimada
        ? (_quantidadeNoCarrinho / pesoMedioGramas).round()
        : _quantidadeNoCarrinho;

    final bool eFavorito = widget.favoritosIds.contains(_produtoId);
    final String nomeProduto = prod['nome'] ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          nomeProduto.isNotEmpty ? nomeProduto : 'Detalhes do Produto',
          style: const TextStyle(fontSize: 16),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
        actions: [
          IconButton(
            icon: Icon(
              eFavorito
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: eFavorito ? Colors.red : Colors.grey,
            ),
            onPressed: () async {
              setState(() {
                if (eFavorito) {
                  widget.favoritosIds.remove(_produtoId);
                } else {
                  widget.favoritosIds.add(_produtoId);
                }
              });

              try {
                await http.post(
                  Uri.parse(
                    '$baseUrl/clientes/${widget.clienteId}/favoritos/$_produtoId',
                  ),
                  headers: {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer ${widget.token}',
                  },
                );
              } catch (e) {
                debugPrint('Erro ao salvar favorito nos detalhes: $e');
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // IMAGEM DO PRODUTO
            Container(
              height: 250,
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child:
              prod['imagem_url'] != null &&
                  prod['imagem_url'].toString().startsWith('http')
                  ? Image.network(prod['imagem_url'], fit: BoxFit.contain)
                  : const Icon(
                Icons.shopping_bag,
                size: 100,
                color: Colors.grey,
              ),
            ),
            const Divider(height: 1),

            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nomeProduto,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // EXIBIÇÃO INTELIGENTE DE PREÇO (NORMAL VS CLUBE / UNIDADE VS KG)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (temPrecoClube) ...[
                        Row(
                          children: [
                            Text(
                              'R\$ ${precoNormalExibido.toStringAsFixed(2).replaceAll('.', ',')}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.grey,
                                decoration: TextDecoration.lineThrough,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'PREÇO CLUBE',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],
                      Row(
                        children: [
                          Text(
                            'R\$ ${(temPrecoClube ? precoClubeExibido : precoNormalExibido).toStringAsFixed(2).replaceAll('.', ',')}',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: temPrecoClube
                                  ? const Color(0xFFD97706)
                                  : AppColors.primaria,
                            ),
                          ),
                          Text(
                            vendaPorUnidadeEstimada
                                ? ' /un'
                                : '/${pesavel ? 'kg' : (prod['unidade'] ?? 'un')}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // AVISO EXPLICATIVO (UNIDADE COM PESO MÉDIO OU PESÁVEL EM KG)
                  if (vendaPorUnidadeEstimada) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _mostrarExplicacaoPesoMedio(
                        nomeProduto: nomeProduto,
                        pesoMedioGramas: pesoMedioGramas,
                        precoKg: precoKgReferencia,
                        precoUnidadeEstimado: precoUnidadeReferencia,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.scale_outlined,
                              size: 16,
                              color: AppColors.primaria,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Peso médio: ${pesoMedioGramas}g · R\$ ${precoKgReferencia.toStringAsFixed(2).replaceAll('.', ',')}/kg',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _buildIconeInfoDart(tamanho: 18),
                          ],
                        ),
                      ),
                    ),
                  ] else if (pesavel) ...[
                    const SizedBox(height: 6),
                    const Row(
                      children: [
                        Icon(
                          Icons.scale_outlined,
                          size: 14,
                          color: Colors.grey,
                        ),
                        SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Produto vendido por peso (incrementos de 250g), preço final pode variar',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                              fontStyle: FontStyle.italic,
                            ),
                            maxLines: 2,
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 20),
                  const Text(
                    'Descrição',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    prod['descricao'] ??
                        prod['detalhes'] ??
                        'Sem descrição disponível.',
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ],
              ),
            ),

            const Divider(height: 24),

            // SEÇÃO "QUEM VIU ESTE ITEM, TAMBÉM VIU"
            _buildQuemViuTambemViu(),
          ],
        ),
      ),

      // BARRA INFERIOR DE COMPRA E AJUSTE DE QUANTIDADE / PESO
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              // CONTROLE DE QUANTIDADE / PESO
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.remove,
                        size: 20,
                        color: AppColors.primaria,
                      ),
                      onPressed: () {
                        if (vendaPorUnidadeEstimada) {
                          final int novasUn = unidadesNoCarrinho - 1;
                          _alterarQuantidade(
                            novasUn > 0 ? novasUn * pesoMedioGramas : 0,
                          );
                        } else if (pesavel) {
                          if (_quantidadeNoCarrinho > 250) {
                            _alterarQuantidade(_quantidadeNoCarrinho - 250);
                          } else {
                            _alterarQuantidade(0);
                          }
                        } else {
                          if (_quantidadeNoCarrinho > 1) {
                            _alterarQuantidade(_quantidadeNoCarrinho - 1);
                          } else {
                            _alterarQuantidade(0);
                          }
                        }
                      },
                    ),
                    GestureDetector(
                      onTap: (pesavel && !vendaPorUnidadeEstimada)
                          ? _abrirModalPeso
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          vendaPorUnidadeEstimada
                              ? '${unidadesNoCarrinho == 0 ? 1 : unidadesNoCarrinho} un'
                              : (_quantidadeNoCarrinho == 0
                              ? (pesavel ? '0,250kg' : '1')
                              : (pesavel
                              ? '${(_quantidadeNoCarrinho / 1000.0).toStringAsFixed(3).replaceAll('.', ',')}kg'
                              : '$_quantidadeNoCarrinho')),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaria,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.add,
                        size: 20,
                        color: AppColors.primaria,
                      ),
                      onPressed: () {
                        if (vendaPorUnidadeEstimada) {
                          final int novasUn =
                              (unidadesNoCarrinho == 0
                                  ? 1
                                  : unidadesNoCarrinho) +
                                  1;
                          _alterarQuantidade(novasUn * pesoMedioGramas);
                        } else if (pesavel) {
                          _alterarQuantidade(
                            _quantidadeNoCarrinho == 0
                                ? 250
                                : _quantidadeNoCarrinho + 250,
                          );
                        } else {
                          _alterarQuantidade(_quantidadeNoCarrinho + 1);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),

              // BOTÃO DE ADICIONAR / CONFIRMAR NO CARRINHO
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaria,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () {
                      if (_quantidadeNoCarrinho == 0) {
                        if (vendaPorUnidadeEstimada) {
                          _alterarQuantidade(pesoMedioGramas);
                        } else {
                          _alterarQuantidade(pesavel ? 250 : 1);
                        }
                      }
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '$nomeProduto atualizado no carrinho!',
                          ),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.shopping_cart_outlined,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'Adicionar',
                      style: TextStyle(
                        fontSize: 15,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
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
}