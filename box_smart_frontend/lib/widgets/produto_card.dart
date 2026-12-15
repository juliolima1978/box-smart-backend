import 'package:flutter/material.dart';
import '../main.dart'; // Ajuste conforme a localização de AppColors no seu projeto
import '../services/cart_observacoes_service.dart';

class ProdutoCard extends StatefulWidget {
  final Map<String, dynamic> produto;
  final Map<int, int> carrinho;
  final Set<int> favoritosIds;
  final List<dynamic> produtosListaGlobal;
  final VoidCallback onCarrinhoAlterado;
  final Function(int) onToggleFavorito;
  final VoidCallback onTapDetalhes;

  const ProdutoCard({
    super.key,
    required this.produto,
    required this.carrinho,
    required this.favoritosIds,
    required this.produtosListaGlobal,
    required this.onCarrinhoAlterado,
    required this.onToggleFavorito,
    required this.onTapDetalhes,
  });

  @override
  State<ProdutoCard> createState() => _ProdutoCardState();
}

class _ProdutoCardState extends State<ProdutoCard> {
  Map<String, dynamic> get _produtoCompleto {
    final Map<String, dynamic> prodMap = Map<String, dynamic>.from(
      widget.produto,
    );

    if (widget.produtosListaGlobal.isNotEmpty) {
      final idBusca =
          prodMap['id']?.toString() ?? prodMap['codigo']?.toString();
      if (idBusca != null) {
        final completo = widget.produtosListaGlobal.firstWhere((p) {
          if (p is! Map) return false;
          final idGlobal = p['id']?.toString() ?? p['codigo']?.toString();
          return idGlobal == idBusca;
        }, orElse: () => <String, dynamic>{});

        if (completo.isNotEmpty && completo is Map<String, dynamic>) {
          prodMap.addAll(completo);
        }
      }
    }
    return prodMap;
  }

  int get _produtoId {
    final prod = _produtoCompleto;
    final dynamic rawId = prod['id'] ?? prod['codigo'];
    return int.tryParse(rawId.toString()) ??
        (rawId is int ? rawId : widget.produto.hashCode);
  }

  /// Bloqueia itens industrializados, bebidas e limpeza para evitar falsos
  /// positivos por sabor/aroma no nome (ex.: "Detergente Ypê Limão 500ml").
  bool _ehProdutoIndustrializadoOuNaoHortifruti(
      String nomeLower,
      String unLower,
      ) {
    const unidadesFixas = [
      'un',
      'und',
      'unidade',
      'unidades',
      'pct',
      'pacote',
      'cx',
      'caixa',
      'fr',
      'frasco',
      'gf',
      'garrafa',
      'lt',
      'lata',
      'ml',
      'l',
      'litro',
      'bd',
      'bandeja',
      'sc',
      'saco',
    ];
    if (unidadesFixas.contains(unLower)) {
      return true;
    }

    const palavrasBloqueadas = [
      'detergente',
      'sabão',
      'sabao',
      'sabonete',
      'amaciante',
      'desinfetante',
      'água sanitária',
      'agua sanitaria',
      'limpador',
      'esponja',
      'shampoo',
      'condicionador',
      'creme',
      'suco',
      'néctar',
      'nectar',
      'refrigerante',
      'refresco',
      'chá',
      'cha ',
      'molho',
      'extrato',
      'polpa',
      'ketchup',
      'catchup',
      'biscoito',
      'bolacha',
      'bala',
      'chiclete',
      'gelatina',
      'iogurte',
      'doce',
      'geleia',
      'geléia',
      'bolo',
      'sorvete',
      'picolé',
      'picole',
      'tempero',
      'caldo',
      'essência',
      'essencia',
      'aroma',
      'ypê',
      'ype',
      'limpol',
      'minuano',
      '500ml',
      '1l',
      '2l',
    ];

    return palavrasBloqueadas.any((p) => nomeLower.contains(p));
  }

  bool get _ehProdutoAcougue {
    final prod = _produtoCompleto;
    final String nomeProd = (prod['nome'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    final String un = (prod['unidade'] ?? prod['unidade_medida'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    if (_ehProdutoIndustrializadoOuNaoHortifruti(nomeProd, un)) {
      return false;
    }

    final String catNome =
    (prod['categoria_nome'] ??
        prod['categoria'] ??
        prod['departamento'] ??
        '')
        .toString()
        .toLowerCase();

    if (catNome.contains('açougue') ||
        catNome.contains('acougue') ||
        catNome.contains('carnes') ||
        catNome.contains('bovino') ||
        catNome.contains('suíno') ||
        catNome.contains('suino') ||
        catNome.contains('aves')) {
      return true;
    }

    const palavrasChave = [
      'patinho',
      'alcatra',
      'contra',
      'coxão',
      'coxao',
      'maminha',
      'picanha',
      'fraldinha',
      'acém',
      'acem',
      'músculo',
      'musculo',
      'costela',
      'filé mignon',
      'file mignon',
      'cupim',
      'lagarto',
      'paleta',
      'moída',
      'moida',
      'carne',
      'frango',
      'lombo',
      'pernil',
      'bisteca',
    ];

    return palavrasChave.any((p) => nomeProd.contains(p));
  }

  bool get _eVariavelPorPeso {
    final prod = _produtoCompleto;
    final String nome = (prod['nome'] ?? '').toString().toLowerCase().trim();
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
    if (['kg', 'quilo', 'quilos'].contains(un) || un.startsWith('kg')) {
      return true;
    }

    if (_ehProdutoIndustrializadoOuNaoHortifruti(nome, un)) {
      return false;
    }

    const palavrasPesaveis = [
      'patinho',
      'alcatra',
      'contra filé',
      'contra-filé',
      'contrafile',
      'moída',
      'moida',
      'carne',
      'frango',
      'queijo',
      'presunto',
      'banana',
      'maçã',
      'maca',
      'laranja',
      'goiaba',
      'melão',
      'melao',
      'laranja lima',
      'tomate',
      'batata lavada',
      'cebola',
      'mamão',
      'mamao',
      'manga',
      'limão',
      'limao',
      'pão francês',
      'pao frances',
      'abacate',
      'pera ',
      'pêra',
      'cenoura',
      'chuchu',
      'pimentão',
      'pimentao',
    ];

    return palavrasPesaveis.any((p) => nome.contains(p));
  }

  /// Retorna o peso médio unitário em gramas para itens pesáveis de hortifrúti
  /// vendidos por unidade no hábito do cliente. Retorna null para carnes/frios.
  int? get _pesoMedioUnitarioGramas {
    if (!_eVariavelPorPeso) return null;
    final prod = _produtoCompleto;

    final dynamic pesoDb =
        prod['peso_medio_gramas'] ?? prod['peso_unitario_gramas'];
    if (pesoDb != null) {
      final int? parsed = int.tryParse(pesoDb.toString());
      if (parsed != null && parsed > 0) return parsed;
    }

    final String nome = (prod['nome'] ?? '').toString().toLowerCase().trim();
    final String un = (prod['unidade'] ?? prod['unidade_medida'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    if (_ehProdutoIndustrializadoOuNaoHortifruti(nome, un)) {
      return null;
    }

    if (nome.contains('banana')) return 150;
    if (nome.contains('picanha') || nome.contains('fraldinha') || nome.contains('ancho')) return 1000;
    //if (nome.contains('filé de frango')) return 100;
    if (nome.contains('frango inteiro')) return 2500;
    if (nome.contains('peru sadia congelado') ||
        nome.contains('peru congelado') ||
        nome.contains('peru inteiro')) return 3800;
    if (nome.contains('goiaba')) return 350;
    if (nome.contains('melão') || nome.contains('melao')) return 1250;
    if (nome.contains('maçã') || nome.contains('maca')) return 180;
    if (nome.contains('laranja')) return 200;
    if (nome.contains('tomate')) return 150;
    if (nome.contains('batata')) return 180;
    if (nome.contains('francês') || nome.contains('frances')) return 50;
    if (nome.contains('cebola')) return 160;
    if (nome.contains('limão') || nome.contains('limao')) return 100;
    if (nome.contains('manga')) return 350;
    if (nome.contains('mamão') || nome.contains('mamao')) return 600;
    if (nome.contains('abacate')) return 450;
    if (nome.contains('pera ') ||
        nome.startsWith('pera') ||
        nome.contains('pêra')) {
      return 180;
    }
    if (nome.contains('cenoura')) return 150;
    if (nome.contains('chuchu')) return 250;
    if (nome.contains('pimentão') || nome.contains('pimentao')) return 160;

    return null;
  }

  bool get _semEstoque {
    final prod = _produtoCompleto;
    final dynamic rawEstoque =
        prod['estoque'] ??
            prod['qtd_estoque'] ??
            prod['quantidade_estoque'] ??
            prod['saldo_estoque'];
    if (rawEstoque == null) return false;
    final double? estoqueNum = double.tryParse(
      rawEstoque.toString().replaceAll(',', '.'),
    );
    return estoqueNum != null && estoqueNum <= 0;
  }

  int get _quantidadeNoCarrinho => widget.carrinho[_produtoId] ?? 0;

  void _salvarCorteNosIds(String? corte) {
    CartObservacoesService.definirCorte(_produtoId, corte);
    final int? idReal = int.tryParse((_produtoCompleto['id'] ?? '').toString());
    if (idReal != null && idReal != _produtoId) {
      CartObservacoesService.definirCorte(idReal, corte);
    }
  }

  void _removerCorteDosIds() {
    CartObservacoesService.removerCorte(_produtoId);
    final int? idReal = int.tryParse((_produtoCompleto['id'] ?? '').toString());
    if (idReal != null && idReal != _produtoId) {
      CartObservacoesService.removerCorte(idReal);
    }
  }

  void _alterarQuantidade(int novaQuantidade) {
    setState(() {
      if (novaQuantidade <= 0) {
        widget.carrinho.remove(_produtoId);
        _removerCorteDosIds();
      } else {
        widget.carrinho[_produtoId] = novaQuantidade;
      }
    });
    widget.onCarrinhoAlterado();
  }

  Widget _buildIconeInfoDart({double tamanho = 14}) {
    return Container(
      width: tamanho,
      height: tamanho,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primaria, width: 1.3),
      ),
      child: Text(
        'i',
        style: TextStyle(
          fontSize: tamanho * 0.65,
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
    final String precoUnFmt = precoUnidadeEstimado
        .toStringAsFixed(2)
        .replaceAll('.', ',');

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

  /// Modal exclusivo para produtos de açougue vendidos por unidade (ex.: bandeja/peça unitária)
  void _abrirModalCorteUnidade() {
    final prod = _produtoCompleto;
    const List<String> opcoesCorte = [
      'Em bife',
      'Peça inteira',
      'Moído',
      'Em cubos / Iscas',
      'Para panela',
    ];

    final String? corteAtual = CartObservacoesService.obterCorte(_produtoId);
    String corteSelecionado = opcoesCorte.contains(corteAtual)
        ? corteAtual!
        : opcoesCorte.first;
    final TextEditingController obsController = TextEditingController(
      text: (corteAtual != null && !opcoesCorte.contains(corteAtual))
          ? corteAtual
          : '',
    );

    showDialog(
      context: context,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.content_cut_rounded,
                    color: AppColors.primaria,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Corte: ${prod['nome'] ?? ''}',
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
                        'Como deseja o corte?',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: corteSelecionado,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        items: opcoesCorte
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                        )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setStateModal(() {
                              corteSelecionado = val;
                              obsController.clear();
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: obsController,
                        decoration: const InputDecoration(
                          labelText: 'Observação do corte (opcional)',
                          hintText: 'Ex: Bifes finos, sem gordura...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        style: const TextStyle(fontSize: 12.5),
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
                    final String corteFinal =
                    obsController.text.trim().isNotEmpty
                        ? obsController.text.trim()
                        : corteSelecionado;
                    _salvarCorteNosIds(corteFinal);
                    _alterarQuantidade(
                      _quantidadeNoCarrinho > 0 ? _quantidadeNoCarrinho : 1,
                    );
                    Navigator.pop(modalContext);
                  },
                  child: const Text(
                    'Confirmar',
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
      },
    );
  }

  void _abrirModalPeso() {
    final prod = _produtoCompleto;
    final bool ehAcougue = _ehProdutoAcougue;

    const List<String> opcoesCorte = [
      'Em bife',
      'Peça inteira',
      'Moído',
      'Em cubos / Iscas',
      'Para panela',
    ];

    final String? corteSalvo = CartObservacoesService.obterCorte(_produtoId);
    String corteSelecionado = opcoesCorte.contains(corteSalvo)
        ? corteSalvo!
        : opcoesCorte.first;
    final TextEditingController obsCorteController = TextEditingController(
      text: (corteSalvo != null && !opcoesCorte.contains(corteSalvo))
          ? corteSalvo
          : '',
    );

    int gramasAtuais = _quantidadeNoCarrinho > 0 ? _quantidadeNoCarrinho : 500;
    double kgInicial = gramasAtuais / 1000.0;

    final TextEditingController pesoController = TextEditingController(
      text: kgInicial.toStringAsFixed(3).replaceAll('.', ','),
    );

    showDialog(
      context: context,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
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
                      if (ehAcougue) ...[
                        const Text(
                          'Como deseja o corte?',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: corteSelecionado,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          items: opcoesCorte
                              .map(
                                (c) =>
                                DropdownMenuItem(value: c, child: Text(c)),
                          )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setStateModal(() {
                                corteSelecionado = val;
                                obsCorteController.clear();
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: obsCorteController,
                          decoration: const InputDecoration(
                            labelText: 'Outro corte / observação (opcional)',
                            hintText: 'Ex: Bifes finos sem gordura',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        const SizedBox(height: 14),
                      ],
                      const Text(
                        'Informe a quantidade (kg):',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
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

                    if (ehAcougue) {
                      final String corteFinal =
                      obsCorteController.text.trim().isNotEmpty
                          ? obsCorteController.text.trim()
                          : corteSelecionado;
                      _salvarCorteNosIds(corteFinal);
                    }

                    _alterarQuantidade(gramas);
                    Navigator.pop(modalContext);
                  },
                  child: const Text(
                    'Confirmar',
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
      },
    );
  }

  Widget _botaoSugestao(
      String texto,
      double pesoKg,
      TextEditingController controller,
      ) {
    return InkWell(
      onTap: () =>
      controller.text = pesoKg.toStringAsFixed(3).replaceAll('.', ','),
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
    final bool semEstoque = _semEstoque;
    final String unidadeDisplay = pesavel ? 'kg' : (prod['unidade'] ?? 'un');

    // FLAGS
    final dynamic rawMaisVendido =
        prod['mais_vendido'] ?? prod['is_mais_vendido'] ?? prod['maisVendido'];
    final bool eMaisVendido =
        rawMaisVendido == true ||
            rawMaisVendido == 1 ||
            rawMaisVendido.toString().toLowerCase() == 'true' ||
            rawMaisVendido.toString() == '1';

    final dynamic rawDestaque =
        prod['destaque'] ?? prod['is_destaque'] ?? prod['destacado'];
    final bool eDestaque =
        rawDestaque == true ||
            rawDestaque == 1 ||
            rawDestaque.toString().toLowerCase() == 'true' ||
            rawDestaque.toString() == '1';

    // PREÇOS (Base por kg ou unidade padrão)
    final double precoNormal =
        double.tryParse(prod['preco'].toString().replaceAll(',', '.')) ?? 0.0;

    final dynamic precoClubeRaw = prod['preco_clube'];
    final double precoClube = (precoClubeRaw != null)
        ? (double.tryParse(precoClubeRaw.toString().replaceAll(',', '.')) ??
        0.0)
        : 0.0;

    final bool ehOferta = precoClube > 0 && precoClube < precoNormal;
    final bool eFavorito = widget.favoritosIds.contains(_produtoId);
    final String nomeProduto = prod['nome'] ?? '';

    // Cálculos unitários quando for hortifrúti com peso médio
    final double fatorUnidade = vendaPorUnidadeEstimada
        ? (pesoMedioGramas / 1000.0)
        : 1.0;
    final double precoNormalExibido = precoNormal * fatorUnidade;
    final double precoClubeExibido = precoClube * fatorUnidade;
    final double precoKgReferencia = ehOferta ? precoClube : precoNormal;
    final double precoUnidadeReferencia = ehOferta
        ? precoClubeExibido
        : precoNormalExibido;

    // Quantidade exibida no contador (em unidades para hortifrúti ou gramas/un)
    final int unidadesNoCarrinho = vendaPorUnidadeEstimada
        ? (_quantidadeNoCarrinho / pesoMedioGramas).round()
        : _quantidadeNoCarrinho;

    return GestureDetector(
      onTap: widget.onTapDetalhes,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.fundo,
          border: Border.all(color: Colors.grey.shade200, width: 0.5),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 6.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // TOPO: Favorito
                      Align(
                        alignment: Alignment.topRight,
                        child: GestureDetector(
                          onTap: () => widget.onToggleFavorito(_produtoId),
                          child: Icon(
                            eFavorito
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 18,
                            color: eFavorito
                                ? Colors.red
                                : Colors.grey.shade400,
                          ),
                        ),
                      ),

                      // IMAGEM (Com respiro superior para não colidir com avisos)
                      Expanded(
                        flex: 5,
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: (pesavel && !vendaPorUnidadeEstimada) ? 20 : 4,
                            bottom: 4,
                          ),
                          child: Center(
                            child:
                            prod['imagem_url'] != null &&
                                prod['imagem_url'].toString().startsWith(
                                  'http',
                                )
                                ? Image.network(
                              prod['imagem_url'],
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.shopping_bag_outlined,
                                size: 40,
                                color: Colors.grey,
                              ),
                            )
                                : const Icon(
                              Icons.shopping_bag_outlined,
                              size: 40,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ),

                      // CORPO: Nome, Preços e Botão
                      Expanded(
                        flex: 8,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              nomeProduto,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF333333),
                                height: 1.15,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                            const Spacer(),

                            // BLOCO DE PREÇOS
                            if (ehOferta) ...[
                              Text(
                                vendaPorUnidadeEstimada
                                    ? 'R\$ ${precoNormalExibido.toStringAsFixed(2).replaceAll('.', ',')} /un'
                                    : 'R\$ ${precoNormal.toStringAsFixed(2).replaceAll('.', ',')} $unidadeDisplay',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFD32F2F),
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.topCenter,
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.fromLTRB(
                                      2,
                                      9,
                                      2,
                                      4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFBC02D),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Column(
                                      children: [
                                        const Text(
                                          'Cliente APP',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF424242),
                                          ),
                                        ),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            vendaPorUnidadeEstimada
                                                ? 'R\$ ${precoClubeExibido.toStringAsFixed(2).replaceAll('.', ',')} /un'
                                                : 'R\$ ${precoClube.toStringAsFixed(2).replaceAll('.', ',')}',
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w900,
                                              color: Color(0xFF333333),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    top: -7,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0D47A1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'BOX PRIME',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w900,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ] else ...[
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  vendaPorUnidadeEstimada
                                      ? 'R\$ ${precoNormalExibido.toStringAsFixed(2).replaceAll('.', ',')} /un'
                                      : 'R\$ ${precoNormal.toStringAsFixed(2).replaceAll('.', ',')} $unidadeDisplay',
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E3A8A),
                                  ),
                                ),
                              ),
                            ],

                            // LINHA EXPLICATIVA DE PESO MÉDIO + BOTÃO (i)
                            if (vendaPorUnidadeEstimada) ...[
                              const SizedBox(height: 3),
                              InkWell(
                                borderRadius: BorderRadius.circular(4),
                                onTap: () => _mostrarExplicacaoPesoMedio(
                                  nomeProduto: nomeProduto,
                                  pesoMedioGramas: pesoMedioGramas,
                                  precoKg: precoKgReferencia,
                                  precoUnidadeEstimado: precoUnidadeReferencia,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 1,
                                    horizontal: 2,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Média ${pesoMedioGramas}g · R\$ ${precoKgReferencia.toStringAsFixed(2).replaceAll('.', ',')}/kg',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey.shade700,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 3),
                                      _buildIconeInfoDart(tamanho: 13),
                                    ],
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 5),

                            // BOTÃO ADICIONAR / CONTADOR
                            semEstoque
                                ? Container(
                              width: double.infinity,
                              height: 33,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Indisponível',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black54,
                                ),
                              ),
                            )
                                : unidadesNoCarrinho == 0
                                ? SizedBox(
                              width: double.infinity,
                              height: 33,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(
                                    0xFF00A859,
                                  ),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      6,
                                    ),
                                  ),
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: () {
                                  if (vendaPorUnidadeEstimada) {
                                    _alterarQuantidade(pesoMedioGramas);
                                  } else if (pesavel) {
                                    _abrirModalPeso();
                                  } else if (_ehProdutoAcougue) {
                                    _abrirModalCorteUnidade();
                                  } else {
                                    _alterarQuantidade(1);
                                  }
                                },
                                icon: const Icon(
                                  Icons.shopping_cart_outlined,
                                  size: 15,
                                  color: Colors.white,
                                ),
                                label: const Text(
                                  'Adicionar',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            )
                                : Container(
                              height: 33,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFF00A859),
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                                children: [
                                  IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(
                                      Icons.remove,
                                      size: 18,
                                      color: Color(0xFF00A859),
                                    ),
                                    onPressed: () {
                                      if (vendaPorUnidadeEstimada) {
                                        final int novasUn =
                                            unidadesNoCarrinho - 1;
                                        _alterarQuantidade(
                                          novasUn > 0
                                              ? novasUn * pesoMedioGramas
                                              : 0,
                                        );
                                      } else if (pesavel) {
                                        _alterarQuantidade(
                                          _quantidadeNoCarrinho > 250
                                              ? _quantidadeNoCarrinho -
                                              250
                                              : 0,
                                        );
                                      } else {
                                        _alterarQuantidade(
                                          _quantidadeNoCarrinho - 1,
                                        );
                                      }
                                    },
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap:
                                      (pesavel &&
                                          !vendaPorUnidadeEstimada)
                                          ? _abrirModalPeso
                                          : (_ehProdutoAcougue
                                          ? _abrirModalCorteUnidade
                                          : null),
                                      child: Center(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            vendaPorUnidadeEstimada
                                                ? '$unidadesNoCarrinho un'
                                                : (pesavel
                                                ? '${(_quantidadeNoCarrinho / 1000.0).toStringAsFixed(3).replaceAll('.', ',')}kg'
                                                : '$_quantidadeNoCarrinho'),
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(
                                      Icons.add,
                                      size: 18,
                                      color: Color(0xFF00A859),
                                    ),
                                    onPressed: () {
                                      if (vendaPorUnidadeEstimada) {
                                        _alterarQuantidade(
                                          (unidadesNoCarrinho + 1) *
                                              pesoMedioGramas,
                                        );
                                      } else if (pesavel) {
                                        _alterarQuantidade(
                                          _quantidadeNoCarrinho + 250,
                                        );
                                      } else {
                                        _alterarQuantidade(
                                          _quantidadeNoCarrinho + 1,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // SELOS FLUTUANTES
                if ((eMaisVendido || eDestaque) && !semEstoque)
                  Positioned(
                    top: 0,
                    left: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF57C00),
                        borderRadius: BorderRadius.only(
                          bottomRight: Radius.circular(6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            size: 8,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            eDestaque ? 'DESTAQUE' : 'MAIS VENDIDO',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 7,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Aviso flutuante apenas para pesáveis vendidos em kg (carnes/frios),
                // já que os de unidade têm o aviso dedicado e botão (i) abaixo do preço.
                if (pesavel && !vendaPorUnidadeEstimada)
                  Positioned(
                    top: 22,
                    left: 8,
                    right: 8,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Icon(
                          Icons.scale_outlined,
                          size: 10,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            'Preço sujeito a variação',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.bold,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
