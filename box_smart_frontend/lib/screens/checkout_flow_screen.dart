import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../auth_screen.dart';
import '../main.dart';
import '../services/session_service.dart';
import '../services/cart_observacoes_service.dart';
import 'endereco_screen.dart';
import 'home_screen.dart';
//import 'profile_screen.dart';

class CheckoutFlowScreen extends StatefulWidget {
  final int clienteId;
  final String clienteNome;
  final String token;
  final String baseUrl;
  final Map<int, int> carrinho;
  final List<dynamic> produtosListaGlobal;
  final Set<int> favoritosIds;

  const CheckoutFlowScreen({
    super.key,
    required this.clienteId,
    required this.clienteNome,
    required this.token,
    required this.baseUrl,
    required this.carrinho,
    required this.produtosListaGlobal,
    required this.favoritosIds,
  });

  @override
  State<CheckoutFlowScreen> createState() => _CheckoutFlowScreenState();
}

class _CheckoutFlowScreenState extends State<CheckoutFlowScreen> {
  int _etapaAtual = 0; // 0: Carrinho, 1: Dados, 2: Entrega, 3: Pagamento

  int _clienteIdEfetivo = 0;
  String _tokenEfetivo = '';
  String _clienteNome = '';
  String _clienteEmail = 'Carregando...';
  String _clienteTelefone = 'Carregando...';
  String _clienteCpf = '';
  bool _carregandoDadosCliente = true;

  // Preferências
  String? _opcaoSubstituicao;
  String? _desejaCpfNota;

  // Cupom de Desconto
  final TextEditingController _cupomController = TextEditingController();
  double _valorDescontoCupom = 0.0;
  String? _codigoCupomAplicado;
  bool _carregandoCupom = false;

  // Entrega, Frete e Regras de Separação/Delivery (Horário 08h-13h, Feriados e Raio 16km)
  String _tipoEntrega = 'retirada'; // 'retirada' ou 'delivery'
  int? _enderecoSelecionadoId;
  String _enderecoEntrega = 'Endereço não selecionado';
  String _enderecoCep = '';
  double? _enderecoLat;
  double? _enderecoLng;
  double _valorFreteCalculado = 8.00;
  bool _carregandoFrete = false;

  bool _entregaHoje = true;
  String _mensagemPrevisaoEntrega =
      'Nossa separação e delivery funcionam de Segunda a Sábado, das 08:00 às 13:00 (exceto domingos e feriados).';
  bool _enderecoDentroDoRaio = true;
  String? _mensagemCoberturaRaio;

  // Pagamento e Troco
  String _formaPagamento = 'pix';
  bool _precisaTroco = false;
  final TextEditingController _trocoController = TextEditingController();

  final List<String> _titulosEtapas = [
    'Carrinho',
    'Dados',
    'Entrega',
    'Pagamento',
  ];

  @override
  void initState() {
    super.initState();
    _clienteIdEfetivo = widget.clienteId;
    _tokenEfetivo = widget.token;
    _clienteNome = widget.clienteNome;
    _carregarSessaoECliente();
    _consultarRegrasDelivery();
  }

  Future<void> _carregarSessaoECliente() async {
    final sessao = await SessionService.carregarSessao();
    if (mounted) {
      setState(() {
        if (_clienteIdEfetivo <= 0) {
          _clienteIdEfetivo = sessao['clienteId'] ?? 0;
        }
        if (_tokenEfetivo.trim().isEmpty || _tokenEfetivo == 'null') {
          _tokenEfetivo = sessao['token'] ?? '';
        }
        if (_clienteNome.isEmpty || _clienteNome == 'Cliente') {
          _clienteNome = sessao['clienteNome'] ?? widget.clienteNome;
        }
        _clienteEmail =
            sessao['email'] ?? sessao['clienteEmail'] ?? 'Não informado';
        _clienteTelefone =
            sessao['telefone'] ?? sessao['clienteTelefone'] ?? 'Não informado';
        _clienteCpf = sessao['cpf'] ?? sessao['cpfCliente'] ?? '';
      });
    }
    await _buscarDadosClienteApi();
  }

  Future<void> _buscarDadosClienteApi() async {
    if (_clienteIdEfetivo <= 0) {
      if (mounted) setState(() => _carregandoDadosCliente = false);
      return;
    }

    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/clientes/'),
        headers: {'Authorization': 'Bearer $_tokenEfetivo'},
      );
      if (response.statusCode == 200 && mounted) {
        List clientes = jsonDecode(response.body);
        var clienteLogado = clientes.firstWhere(
              (c) => c['id'].toString() == _clienteIdEfetivo.toString(),
          orElse: () => null,
        );

        if (clienteLogado != null) {
          setState(() {
            _clienteNome = clienteLogado['nome'] ?? _clienteNome;
            _clienteEmail = clienteLogado['email'] ?? _clienteEmail;
            _clienteTelefone = clienteLogado['telefone'] ?? _clienteTelefone;
            _clienteCpf = clienteLogado['cpf'] ?? _clienteCpf;
          });
        }
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _carregandoDadosCliente = false);
      }
    }
  }

  Future<void> _consultarRegrasDelivery() async {
    try {
      final Map<String, String> queryParams = {'tipo_entrega': _tipoEntrega};
      if (_tipoEntrega == 'delivery' &&
          _enderecoEntrega != 'Endereço não selecionado') {
        queryParams['endereco'] = _enderecoEntrega;
        if (_enderecoCep.isNotEmpty) {
          queryParams['cep'] = _enderecoCep;
        }
        if (_enderecoLat != null && _enderecoLng != null) {
          queryParams['lat'] = _enderecoLat.toString();
          queryParams['lng'] = _enderecoLng.toString();
        }
      }

      final base = widget.baseUrl.endsWith('/')
          ? widget.baseUrl.substring(0, widget.baseUrl.length - 1)
          : widget.baseUrl;
      final uri = Uri.parse(
        '$base/api/delivery/regras',
      ).replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $_tokenEfetivo'},
      );

      if (response.statusCode == 200 && mounted) {
        final dados = jsonDecode(utf8.decode(response.bodyBytes));
        setState(() {
          _entregaHoje = dados['entrega_hoje'] == true;
          if (dados['mensagem_aviso'] != null) {
            _mensagemPrevisaoEntrega = dados['mensagem_aviso'].toString();
          }
          if (_tipoEntrega == 'delivery' &&
              dados['cobertura'] != null &&
              dados['cobertura'] is Map) {
            _enderecoDentroDoRaio = dados['cobertura']['atendido'] != false;
            _mensagemCoberturaRaio = dados['cobertura']['mensagem']?.toString();
          } else {
            _enderecoDentroDoRaio = true;
            _mensagemCoberturaRaio = null;
          }
        });
      }
    } catch (e) {
      debugPrint('Erro ao consultar regras de delivery/separação: $e');
    }
  }

  Future<void> _calcularFreteBackend() async {
    if (_tipoEntrega != 'delivery') {
      setState(() {
        _valorFreteCalculado = 0.0;
        _enderecoDentroDoRaio = true;
        _mensagemCoberturaRaio = null;
      });
      await _consultarRegrasDelivery();
      return;
    }

    setState(() => _carregandoFrete = true);

    try {
      String url =
          '${widget.baseUrl}/api/frete/calcular?subtotal=$_subtotalComDesconto';
      if (_enderecoSelecionadoId != null) {
        url += '&endereco_id=$_enderecoSelecionadoId';
      }

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $_tokenEfetivo',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200 && mounted) {
        final dados = json.decode(response.body);
        setState(() {
          _valorFreteCalculado =
              (dados['valor_frete'] ?? dados['frete'] ?? 8.00).toDouble();
        });
      } else {
        setState(() => _valorFreteCalculado = 8.00);
      }

      await _consultarRegrasDelivery();
    } catch (_) {
      setState(() => _valorFreteCalculado = 8.00);
    } finally {
      if (mounted) setState(() => _carregandoFrete = false);
    }
  }

  @override
  void dispose() {
    _cupomController.dispose();
    _trocoController.dispose();
    super.dispose();
  }

  void _avancarEtapa() {
    if (widget.carrinho.isEmpty && _etapaAtual == 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Seu carrinho está vazio!')));
      return;
    }

    if (_etapaAtual == 0) {
      if (_opcaoSubstituicao == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Por favor, selecione o que fazer com itens indisponíveis.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      if (_desejaCpfNota == null) {
        setState(() {
          _desejaCpfNota = 'nao';
        });
      }

      if (_desejaCpfNota == 'sim' && (_clienteCpf.trim().isEmpty)) {
        setState(() {
          _desejaCpfNota = 'nao';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Atenção: Você não tem CPF cadastrado. A compra será concluída sem CPF na nota.',
            ),
            backgroundColor: Colors.blue,
            duration: Duration(seconds: 4),
          ),
        );
      }
    }

    if (_etapaAtual == 2 && _tipoEntrega == 'delivery') {
      if (_enderecoSelecionadoId == null ||
          _enderecoEntrega == 'Endereço não selecionado') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor, selecione um endereço de entrega.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (!_enderecoDentroDoRaio) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _mensagemCoberturaRaio ??
                  'Endereço fora do raio máximo de 16 km para delivery.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    if (_etapaAtual < 3) {
      setState(() => _etapaAtual++);
      if (_etapaAtual == 2) {
        _consultarRegrasDelivery();
        if (_tipoEntrega == 'delivery') {
          _calcularFreteBackend();
        }
      }
    } else {
      _processarFinalizacaoPedido();
    }
  }

  void _voltarEtapa() {
    if (_etapaAtual > 0) {
      setState(() => _etapaAtual--);
    } else {
      Navigator.pop(context);
    }
  }

  void _removerCupom({bool limparTexto = true}) {
    setState(() {
      _codigoCupomAplicado = null;
      _valorDescontoCupom = 0.0;
      if (limparTexto) {
        _cupomController.clear();
      }
    });
  }

  Future<void> _aplicarCupom({bool silencioso = false}) async {
    final codigo = (_codigoCupomAplicado ?? _cupomController.text)
        .trim()
        .toUpperCase();
    if (codigo.isEmpty) return;

    if (widget.carrinho.isEmpty) {
      _removerCupom();
      return;
    }

    setState(() => _carregandoCupom = true);

    try {
      final response = await http.post(
        Uri.parse('${widget.baseUrl}/api/cupons/validar'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_tokenEfetivo',
        },
        body: jsonEncode({
          'codigo': codigo,
          'subtotal': _subtotalComDesconto,
          'cliente_id': _clienteIdEfetivo,
        }),
      );

      final dados = jsonDecode(utf8.decode(response.bodyBytes));

      if (response.statusCode == 200 && dados['valido'] == true) {
        setState(() {
          _valorDescontoCupom = (dados['valor_desconto'] as num).toDouble();
          _codigoCupomAplicado = dados['codigo'] ?? codigo;
          _cupomController.text = _codigoCupomAplicado!;
        });
        if (!silencioso && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(dados['mensagem'] ?? 'Cupom aplicado com sucesso!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        final bool estavaAplicado = _codigoCupomAplicado != null;
        _removerCupom(limparTexto: estavaAplicado);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                estavaAplicado
                    ? 'Cupom removido: ${dados['detail'] ?? 'não atende mais às regras do carrinho.'}'
                    : (dados['detail'] ?? 'Cupom inválido.'),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (!silencioso && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro de conexão ao validar cupom: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _carregandoCupom = false);
    }
  }

  void _revalidarCupomSeAtivo() {
    if (_codigoCupomAplicado != null) {
      if (widget.carrinho.isEmpty) {
        _removerCupom();
      } else {
        _aplicarCupom(silencioso: true);
      }
    }
  }

  double get _subtotalSemDesconto {
    double subtotal = 0.0;
    widget.carrinho.forEach((prodId, qtdOrGramas) {
      final prod = _encontrarProdutoGlobal(prodId);
      if (prod != null) {
        final double precoNormal =
            double.tryParse(
              prod['preco']?.toString().replaceAll(',', '.') ?? '',
            ) ??
                0.0;
        final bool pesavel = _eVariavelPorPeso(prod);
        double fator = pesavel
            ? (qtdOrGramas / 1000.0)
            : qtdOrGramas.toDouble();
        subtotal += precoNormal * fator;
      }
    });
    return subtotal;
  }

  double get _totalEconomiaClube {
    double economia = 0.0;
    widget.carrinho.forEach((prodId, qtdOrGramas) {
      final prod = _encontrarProdutoGlobal(prodId);
      if (prod != null) {
        final double precoNormal =
            double.tryParse(
              prod['preco']?.toString().replaceAll(',', '.') ?? '',
            ) ??
                0.0;
        final dynamic precoClubeRaw = prod['preco_clube'];
        final double precoClube = precoClubeRaw != null
            ? (double.tryParse(precoClubeRaw.toString().replaceAll(',', '.')) ??
            0.0)
            : 0.0;

        if (precoClube > 0 && precoClube < precoNormal) {
          final bool pesavel = _eVariavelPorPeso(prod);
          double fator = pesavel
              ? (qtdOrGramas / 1000.0)
              : qtdOrGramas.toDouble();
          economia += (precoNormal - precoClube) * fator;
        }
      }
    });
    return economia;
  }

  double get _subtotalComDesconto =>
      _subtotalSemDesconto - _totalEconomiaClube;

  double get _valorTaxaEntrega =>
      _tipoEntrega == 'delivery' ? _valorFreteCalculado : 0.0;

  double get _valorTotalFinal {
    double total =
        _subtotalComDesconto - _valorDescontoCupom + _valorTaxaEntrega;
    return total < 0 ? 0.0 : total;
  }

  Map<String, dynamic>? _encontrarProdutoGlobal(int id) {
    try {
      return widget.produtosListaGlobal.firstWhere((p) {
        if (p is! Map) return false;
        final pid =
            int.tryParse(
              p['id']?.toString() ?? p['codigo']?.toString() ?? '',
            ) ??
                -1;
        return pid == id;
      })
      as Map<String, dynamic>?;
    } catch (_) {
      return null;
    }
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

  bool _eVariavelPorPeso(Map<String, dynamic> prod) {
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
      'pão francês',
      'pao frances',
      'maçã',
      'maca',
      'laranja',
      'tomate',
      'batata',
      'cebola',
      'mamão',
      'mamao',
      'manga',
      'limão',
      'limao',
      'abacate',
      'pera ',
      'pêra',
      'cenoura',
      'chuchu',
      'pimentão',
      'pimentao',
      'goiaba',
      'melão',
      'melao',
    ];

    return palavrasPesaveis.any((p) => nome.contains(p));
  }

  /// Retorna o peso médio unitário em gramas para hortifrúti vendido por unidade
  int? _obterPesoMedioUnitarioGramas(Map<String, dynamic> prod) {
    if (!_eVariavelPorPeso(prod)) return null;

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
    if (nome.contains('maçã') || nome.contains('maca')) return 180;
    if (nome.contains('laranja')) return 200;
    if (nome.contains('francês') || nome.contains('frances')) return 50;
    if (nome.contains('tomate')) return 150;
    if (nome.contains('batata')) return 180;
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
    if (nome.contains('goiaba')) return 350;
    if (nome.contains('melão') || nome.contains('melao')) return 1250;

    return null;
  }

  bool get _temItemVariavelPorPeso {
    for (var prodId in widget.carrinho.keys) {
      final prod = _encontrarProdutoGlobal(prodId);
      if (prod != null && _eVariavelPorPeso(prod)) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFfefefe),
      appBar: AppBar(
        title: const Text('Finalizar Compra', style: TextStyle(fontSize: 16)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: _voltarEtapa,
        ),
      ),
      body: SafeArea(
        bottom: true,
        child: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(_titulosEtapas.length, (index) {
                  bool selecionado = _etapaAtual == index;
                  bool concluido = _etapaAtual > index;

                  return Row(
                    children: [
                      Column(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: concluido || selecionado
                                  ? AppColors.primaria
                                  : Colors.grey.shade300,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: concluido
                                  ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 16,
                              )
                                  : Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _titulosEtapas[index],
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: selecionado
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: selecionado
                                  ? AppColors.primaria
                                  : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      if (index < _titulosEtapas.length - 1)
                        Container(
                          width: 24,
                          height: 2,
                          color: _etapaAtual > index
                              ? AppColors.primaria
                              : Colors.grey.shade300,
                          margin: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 10,
                          ),
                        ),
                    ],
                  );
                }),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: IndexedStack(
                index: _etapaAtual,
                children: [
                  _buildEtapaCarrinhoCompleto(),
                  _buildEtapaDadosPessoais(),
                  _buildEtapaEntrega(),
                  _buildEtapaPagamento(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEtapaCarrinhoCompleto() {
    if (widget.carrinho.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/icones/carrinho_vazio1.png',
                width: 380,
                height: 380,
                fit: BoxFit.contain,
                colorBlendMode: BlendMode.srcIn,
              ),
              const SizedBox(height: 12),
              const Text(
                'Seu carrinho está vazio',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaria,
                ),
                onPressed: () {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (context) => HomeScreen(
                        clienteId: _clienteIdEfetivo,
                        clienteNome: _clienteNome,
                        token: _tokenEfetivo,
                      ),
                    ),
                        (route) => false,
                  );
                },
                child: const Text(
                  'Voltar às compras',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '1. Substituir itens indisponíveis? *',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Selecione uma opção para continuar.',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Reembolso do valor',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: 'reembolso',
                  groupValue: _opcaoSubstituicao,
                  onChanged: (val) => setState(() => _opcaoSubstituicao = val),
                ),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Substituir por produto similar',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: 'similar',
                  groupValue: _opcaoSubstituicao,
                  onChanged: (val) => setState(() => _opcaoSubstituicao = val),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '2. Lista de produtos',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: widget.carrinho.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, index) {
                    final entry = widget.carrinho.entries.elementAt(index);
                    final prodId = entry.key;
                    final qtdOrGramas = entry.value;
                    final prod = _encontrarProdutoGlobal(prodId);

                    if (prod == null) return const SizedBox.shrink();

                    final String nome = prod['nome'] ?? 'Produto';
                    final String? imgUrl = prod['imagem_url'];
                    final String? observacaoCorte =
                    CartObservacoesService.obterCorte(prodId);
                    final bool temObs =
                        observacaoCorte != null && observacaoCorte.trim().isNotEmpty;
                    final bool ehMaturacao =
                        temObs && observacaoCorte.toLowerCase().startsWith('maturação');

                    final String textoObsFormatado = !temObs
                        ? ''
                        : (ehMaturacao ||
                        observacaoCorte.toLowerCase().startsWith('corte:')
                        ? observacaoCorte
                        : 'Corte: $observacaoCorte');

                    final double precoNormal =
                        double.tryParse(
                          prod['preco']?.toString().replaceAll(',', '.') ?? '',
                        ) ??
                            0.0;
                    final dynamic precoClubeRaw = prod['preco_clube'];
                    final double precoClube = precoClubeRaw != null
                        ? (double.tryParse(
                      precoClubeRaw.toString().replaceAll(',', '.'),
                    ) ??
                        0.0)
                        : 0.0;
                    final double precoEfetivo =
                    (precoClube > 0) ? precoClube : precoNormal;

                    final bool pesavel = _eVariavelPorPeso(prod);
                    final int? pesoMedioGramas = _obterPesoMedioUnitarioGramas(prod);
                    final bool vendaPorUnidadeEstimada =
                        pesavel && pesoMedioGramas != null;
                    final int unidadesEstimadas = vendaPorUnidadeEstimada
                        ? (qtdOrGramas / pesoMedioGramas).round().clamp(1, 999)
                        : qtdOrGramas;

                    double totalItem = pesavel
                        ? precoEfetivo * (qtdOrGramas / 1000.0)
                        : precoEfetivo * qtdOrGramas;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 45,
                              height: 45,
                              padding: const EdgeInsets.all(2),
                              child: imgUrl != null && imgUrl.startsWith('http')
                                  ? Image.network(imgUrl, fit: BoxFit.contain)
                                  : const Icon(
                                Icons.shopping_bag,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    nome,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    vendaPorUnidadeEstimada
                                        ? '$unidadesEstimadas un (~${(qtdOrGramas / 1000.0).toStringAsFixed(3).replaceAll('.', ',')} kg) · R\$ ${precoEfetivo.toStringAsFixed(2).replaceAll('.', ',')}/kg'
                                        : 'R\$ ${precoEfetivo.toStringAsFixed(2).replaceAll('.', ',')}${pesavel ? '/kg' : ''}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'R\$ ${totalItem.toStringAsFixed(2).replaceAll('.', ',')}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaria,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        setState(() {
                                          if (vendaPorUnidadeEstimada) {
                                            final int novasUn = unidadesEstimadas - 1;
                                            if (novasUn > 0) {
                                              widget.carrinho[prodId] =
                                                  novasUn * pesoMedioGramas;
                                            } else {
                                              widget.carrinho.remove(prodId);
                                              CartObservacoesService.removerCorte(
                                                prodId,
                                              );
                                            }
                                          } else if (pesavel) {
                                            if (qtdOrGramas > 250) {
                                              widget.carrinho[prodId] =
                                                  qtdOrGramas - 250;
                                            } else {
                                              widget.carrinho.remove(prodId);
                                              CartObservacoesService.removerCorte(
                                                prodId,
                                              );
                                            }
                                          } else {
                                            if (qtdOrGramas > 1) {
                                              widget.carrinho[prodId] = qtdOrGramas - 1;
                                            } else {
                                              widget.carrinho.remove(prodId);
                                              CartObservacoesService.removerCorte(
                                                prodId,
                                              );
                                            }
                                          }
                                        });
                                        _revalidarCupomSeAtivo();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                          ),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Icon(Icons.remove, size: 12),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Text(
                                        vendaPorUnidadeEstimada
                                            ? '$unidadesEstimadas un'
                                            : (pesavel
                                            ? '${(qtdOrGramas / 1000.0).toStringAsFixed(3).replaceAll('.', ',')}kg'
                                            : '$qtdOrGramas'),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () {
                                        setState(() {
                                          if (vendaPorUnidadeEstimada) {
                                            widget.carrinho[prodId] =
                                                (unidadesEstimadas + 1) *
                                                    pesoMedioGramas;
                                          } else if (pesavel) {
                                            widget.carrinho[prodId] = qtdOrGramas + 250;
                                          } else {
                                            widget.carrinho[prodId] = qtdOrGramas + 1;
                                          }
                                        });
                                        _revalidarCupomSeAtivo();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                          ),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Icon(Icons.add, size: 12),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () {
                                        setState(() {
                                          widget.carrinho.remove(prodId);
                                          CartObservacoesService.removerCorte(prodId);
                                        });
                                        _revalidarCupomSeAtivo();
                                      },
                                      child: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 16,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (temObs) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: ehMaturacao
                                  ? Colors.green.shade50
                                  : Colors.red.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: ehMaturacao
                                    ? Colors.green.shade300
                                    : Colors.red.shade200,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle_outline,
                                  size: 14,
                                  color: ehMaturacao
                                      ? Colors.green.shade800
                                      : Colors.redAccent,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    textoObsFormatado,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: ehMaturacao
                                          ? Colors.green.shade900
                                          : Colors.red.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '3. Deseja CPF na nota? *',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Sim',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: 'sim',
                        groupValue: _desejaCpfNota,
                        onChanged: (val) =>
                            setState(() => _desejaCpfNota = val),
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Não',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: 'nao',
                        groupValue: _desejaCpfNota,
                        onChanged: (val) =>
                            setState(() => _desejaCpfNota = val),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '4. Cupom e Resumo',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 12),
                if (_codigoCupomAplicado != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade400),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_offer_rounded,
                          color: Colors.green.shade700,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cupom "$_codigoCupomAplicado" aplicado!',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.green.shade800,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Desconto de R\$ ${_valorDescontoCupom.toStringAsFixed(2).replaceAll('.', ',')}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.green.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_carregandoCupom)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          IconButton(
                            onPressed: () => _removerCupom(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.redAccent,
                              size: 20,
                            ),
                            tooltip: 'Remover cupom',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _cupomController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            hintText: 'Insira seu cupom (Ex: BOX10)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D),
                        ),
                        onPressed: _carregandoCupom ? null : _aplicarCupom,
                        child: _carregandoCupom
                            ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                            : const Text(
                          'Aplicar',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Subtotal',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      'R\$ ${_subtotalSemDesconto.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (_totalEconomiaClube > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Desconto Box Prime (Clube)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '- R\$ ${_totalEconomiaClube.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
                if (_valorDescontoCupom > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Desconto Cupom',
                        style: TextStyle(fontSize: 12, color: Colors.green),
                      ),
                      Text(
                        '- R\$ ${_valorDescontoCupom.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Parcial',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'R\$ ${_valorTotalFinal.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primaria,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaria,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _avancarEtapa,
                    child: const Text(
                      'Continuar para Dados Pessoais',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEtapaDadosPessoais() {
    if (_carregandoDadosCliente) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaria),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Confirme seus dados cadastrais',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 12),
                _buildInfoRow(Icons.person_outline, 'Nome', _clienteNome),
                const Divider(height: 16),
                _buildInfoRow(Icons.email_outlined, 'E-mail', _clienteEmail),
                const Divider(height: 16),
                _buildInfoRow(
                  Icons.phone_outlined,
                  'Telefone',
                  _clienteTelefone,
                ),
                const Divider(height: 16),
                _buildInfoRow(
                  Icons.badge_outlined,
                  'CPF',
                  _clienteCpf.isNotEmpty ? _clienteCpf : 'Não informado',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaria,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _avancarEtapa,
          child: const Text(
            'Continuar para Entrega',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primaria),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEtapaEntrega() {
    final bool bloquearPorRaio =
        _tipoEntrega == 'delivery' && !_enderecoDentroDoRaio;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Escolha a forma de recebimento',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 12),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Retirada no Tescarollo (Grátis)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Seg. a Sáb. das 08:00 às 13:00 (retire na loja)',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  value: 'retirada',
                  groupValue: _tipoEntrega,
                  onChanged: (val) {
                    setState(() {
                      _tipoEntrega = val!;
                      _valorFreteCalculado = 0.0;
                      _enderecoDentroDoRaio = true;
                      _mensagemCoberturaRaio = null;
                    });
                    _consultarRegrasDelivery();
                  },
                ),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Entrega em Domicílio (Delivery)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Seg. a Sáb. das 08:00 às 13:00 (raio de 16 km)',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  value: 'delivery',
                  groupValue: _tipoEntrega,
                  onChanged: (val) {
                    setState(() {
                      _tipoEntrega = val!;
                    });
                    _calcularFreteBackend();
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _entregaHoje ? Colors.green.shade50 : Colors.amber.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _entregaHoje
                  ? Colors.green.shade300
                  : Colors.amber.shade400,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _entregaHoje
                    ? Icons.check_circle_outline
                    : Icons.access_time_rounded,
                color: _entregaHoje
                    ? Colors.green.shade800
                    : Colors.amber.shade900,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _entregaHoje
                          ? (_tipoEntrega == 'delivery'
                          ? 'Previsão: Entrega Hoje'
                          : 'Previsão: Retirada Hoje')
                          : 'Atenção ao Horário de Separação',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _entregaHoje
                            ? Colors.green.shade900
                            : Colors.amber.shade900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _mensagemPrevisaoEntrega,
                      style: TextStyle(
                        fontSize: 12,
                        color: _entregaHoje
                            ? Colors.green.shade900
                            : Colors.amber.shade900,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_tipoEntrega == 'delivery') ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: bloquearPorRaio
                    ? Colors.red.shade400
                    : Colors.grey.shade300,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Endereço de Entrega',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () async {
                        final enderecoSelecionado = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => EnderecoScreen(
                              clienteId: _clienteIdEfetivo,
                              token: _tokenEfetivo,
                              baseUrl: widget.baseUrl,
                            ),
                          ),
                        );

                        if (enderecoSelecionado != null &&
                            enderecoSelecionado is Map) {
                          setState(() {
                            _enderecoSelecionadoId = enderecoSelecionado['id'];
                            final String rua =
                                enderecoSelecionado['rua'] ??
                                    enderecoSelecionado['logradouro'] ??
                                    '';
                            final String numero =
                                enderecoSelecionado['numero']?.toString() ?? '';
                            final String bairro =
                                enderecoSelecionado['bairro'] ?? '';
                            final String cidade =
                                enderecoSelecionado['cidade'] ?? '';
                            _enderecoCep = (enderecoSelecionado['cep'] ?? '')
                                .toString();
                            _enderecoLat = double.tryParse(
                              (enderecoSelecionado['latitude'] ??
                                  enderecoSelecionado['lat'] ??
                                  '')
                                  .toString(),
                            );
                            _enderecoLng = double.tryParse(
                              (enderecoSelecionado['longitude'] ??
                                  enderecoSelecionado['lng'] ??
                                  '')
                                  .toString(),
                            );

                            if (rua.isNotEmpty) {
                              _enderecoEntrega =
                              '$rua, $numero${bairro.isNotEmpty ? " - $bairro" : ""}${cidade.isNotEmpty ? ", $cidade" : ""}${_enderecoCep.isNotEmpty ? " (CEP: $_enderecoCep)" : ""}';
                            } else {
                              _enderecoEntrega = 'Endereço selecionado';
                            }
                          });
                          _calcularFreteBackend();
                        }
                      },
                      child: const Text(
                        'Selecionar / Trocar',
                        style: TextStyle(
                          color: Colors.blue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _enderecoEntrega,
                  style: TextStyle(
                    fontSize: 13,
                    color: _enderecoEntrega == 'Endereço não selecionado'
                        ? Colors.red.shade700
                        : Colors.black87,
                    fontWeight: _enderecoEntrega == 'Endereço não selecionado'
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                if (_carregandoFrete) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(minHeight: 2),
                ],
                if (_mensagemCoberturaRaio != null && !_carregandoFrete) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _enderecoDentroDoRaio
                          ? Colors.blue.shade50
                          : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _enderecoDentroDoRaio
                            ? Colors.blue.shade200
                            : Colors.red.shade300,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          _enderecoDentroDoRaio
                              ? Icons.check_circle_outline
                              : Icons.error_outline_rounded,
                          size: 18,
                          color: _enderecoDentroDoRaio
                              ? Colors.blue.shade800
                              : Colors.red.shade800,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _mensagemCoberturaRaio!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: _enderecoDentroDoRaio
                                  ? FontWeight.normal
                                  : FontWeight.bold,
                              color: _enderecoDentroDoRaio
                                  ? Colors.blue.shade900
                                  : Colors.red.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Resumo da Compra e Frete',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.black87,
                  ),
                ),
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Subtotal',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      'R\$ ${_subtotalSemDesconto.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (_totalEconomiaClube > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Desconto Box Prime (Clube)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '- R\$ ${_totalEconomiaClube.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
                if (_valorDescontoCupom > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Desconto Cupom',
                        style: TextStyle(fontSize: 12, color: Colors.green),
                      ),
                      Text(
                        '- R\$ ${_valorDescontoCupom.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Taxa de Entrega (${_tipoEntrega == 'delivery' ? 'Delivery' : 'Retirada'})',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      _valorTaxaEntrega == 0
                          ? 'GRÁTIS'
                          : 'R\$ ${_valorTaxaEntrega.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total com Frete',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'R\$ ${_valorTotalFinal.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primaria,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: bloquearPorRaio
                ? Colors.grey.shade400
                : AppColors.primaria,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: bloquearPorRaio ? null : _avancarEtapa,
          child: Text(
            bloquearPorRaio
                ? 'Endereço fora do raio de 16 km'
                : 'Continuar para Pagamento',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEtapaPagamento() {
    final bool bloquearPorRaio =
        _tipoEntrega == 'delivery' && !_enderecoDentroDoRaio;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Resumo Detalhado do Pedido',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Subtotal dos Itens',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      'R\$ ${_subtotalSemDesconto.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (_totalEconomiaClube > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Desconto Box Prime (Clube)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '- R\$ ${_totalEconomiaClube.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
                if (_valorDescontoCupom > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Desconto (Cupom: ${_codigoCupomAplicado ?? ""})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                        ),
                      ),
                      Text(
                        '- R\$ ${_valorDescontoCupom.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Taxa de Entrega (${_tipoEntrega == 'delivery' ? 'Delivery' : 'Retirada'})',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      _valorTaxaEntrega == 0
                          ? 'GRÁTIS'
                          : 'R\$ ${_valorTaxaEntrega.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total a Pagar',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'R\$ ${_valorTotalFinal.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primaria,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.blue.shade200),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.event_available_rounded,
                color: Colors.blue.shade800,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _mensagemPrevisaoEntrega,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.blue.shade900,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_temItemVariavelPorPeso)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade300),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.scale_outlined,
                  color: Colors.amber.shade900,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Atenção: Seu pedido contém produtos de peso variável. O valor total é uma estimativa e será ajustado exatamente após a pesagem no balcão da loja.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.amber.shade900,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Forma de Pagamento',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 12),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(
                    Icons.qr_code_rounded,
                    color: Colors.teal,
                  ),
                  title: const Text(
                    'PIX (Aprovação imediata)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: 'pix',
                  groupValue: _formaPagamento,
                  onChanged: (val) => setState(() {
                    _formaPagamento = val!;
                    _precisaTroco = false;
                  }),
                ),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(
                    Icons.credit_card_rounded,
                    color: Colors.blue,
                  ),
                  title: const Text(
                    'Cartão de Crédito / Débito',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: 'cartao_credito',
                  groupValue: _formaPagamento,
                  onChanged: (val) => setState(() {
                    _formaPagamento = val!;
                    _precisaTroco = false;
                  }),
                ),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(
                    Icons.money_rounded,
                    color: Colors.green,
                  ),
                  title: const Text(
                    'Dinheiro na Retirada/Entrega',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: 'Dinheiro',
                  groupValue: _formaPagamento,
                  onChanged: (val) => setState(() => _formaPagamento = val!),
                ),
                if (_formaPagamento == 'Dinheiro') ...[
                  const Divider(height: 20),
                  Row(
                    children: [
                      Checkbox(
                        value: _precisaTroco,
                        onChanged: (val) =>
                            setState(() => _precisaTroco = val ?? false),
                      ),
                      const Text(
                        'Precisa de troco?',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (_precisaTroco)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 8),
                      child: TextField(
                        controller: _trocoController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Troco para quanto? (Ex: 100,00)',
                          prefixText: 'R\$ ',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: bloquearPorRaio
                ? Colors.grey.shade400
                : const Color(0xFF15803D),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: bloquearPorRaio ? null : _processarFinalizacaoPedido,
          child: const Text(
            'Finalizar Pedido Agora',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _processarFinalizacaoPedido() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final List itensPayload = [];

      widget.carrinho.forEach((prodId, qtdOrGramas) {
        final prod = _encontrarProdutoGlobal(prodId);
        if (prod != null) {
          final bool pesavel = _eVariavelPorPeso(prod);
          double quantidadeFinal = pesavel
              ? (qtdOrGramas / 1000.0)
              : qtdOrGramas.toDouble();

          final double precoNormal =
              double.tryParse(
                prod['preco']?.toString().replaceAll(',', '.') ?? '',
              ) ??
                  0.0;
          final dynamic precoClubeRaw = prod['preco_clube'];
          final double precoClube = precoClubeRaw != null
              ? (double.tryParse(
            precoClubeRaw.toString().replaceAll(',', '.'),
          ) ??
              0.0)
              : 0.0;
          final double precoEfetivo =
          (precoClube > 0 && precoClube < precoNormal)
              ? precoClube
              : precoNormal;

          final String? observacaoCorte = CartObservacoesService.obterCorte(
            prodId,
          );

          itensPayload.add({
            'produto_id': prodId,
            'quantidade': quantidadeFinal,
            'preco_unitario': precoEfetivo,
            'observacao_corte': observacaoCorte,
          });
        }
      });

      double valorTrocoPara = 0.0;
      if (_formaPagamento.toLowerCase() == 'dinheiro' && _precisaTroco) {
        String textoTroco = _trocoController.text.trim();
        textoTroco = textoTroco
            .replaceAll('R\$', '')
            .replaceAll(' ', '')
            .replaceAll('.', '')
            .replaceAll(',', '.');
        valorTrocoPara = double.tryParse(textoTroco) ?? 0.0;
      }

      String enderecoFinal = _tipoEntrega == 'delivery'
          ? _enderecoEntrega
          : 'Retirada no Tescarollo';

      final payload = {
        'cliente_id': _clienteIdEfetivo,
        'itens': itensPayload,
        'opcao_substituicao': _opcaoSubstituicao,
        'deseja_cpf_nota': _desejaCpfNota == 'sim',
        'tipo_entrega': _tipoEntrega,
        'endereco_entrega': enderecoFinal,
        'cep': _enderecoCep,
        if (_enderecoLat != null) 'latitude': _enderecoLat,
        if (_enderecoLng != null) 'longitude': _enderecoLng,
        'forma_pagamento': _formaPagamento,
        'troco_para': valorTrocoPara,
        'cupom_codigo': _codigoCupomAplicado,
        'valor_desconto_cupom': _valorDescontoCupom,
        'valor_subtotal': _subtotalSemDesconto,
        'desconto_clube': _totalEconomiaClube,
        'taxa_entrega': _valorTaxaEntrega,
        'valor_total': _valorTotalFinal,
      };

      final String urlCorreta = widget.baseUrl.endsWith('/')
          ? '${widget.baseUrl}pedidos'
          : '${widget.baseUrl}/pedidos';

      final response = await http.post(
        Uri.parse(urlCorreta),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_tokenEfetivo',
        },
        body: jsonEncode(payload),
      );

      if (mounted) Navigator.pop(context); // Fecha o loading

      if (response.statusCode == 200 || response.statusCode == 201) {
        final respostaData = json.decode(response.body);
        final int pedidoId =
            respostaData['id'] ?? respostaData['pedido_id'] ?? 1001;

        final double reciboTotal = _valorTotalFinal;

        // Limpa o carrinho e as observações de corte em memória e no SharedPreferences
        setState(() => widget.carrinho.clear());
        CartObservacoesService.limparTudo();
        try {
          final prefs = await SharedPreferences.getInstance();
          final todasAsChaves = prefs.getKeys();
          for (final chave in todasAsChaves) {
            if (chave.toLowerCase().contains('carrinho') ||
                chave.toLowerCase().contains('cart')) {
              await prefs.remove(chave);
            }
          }
        } catch (e) {
          debugPrint('Erro ao limpar cache local do carrinho: $e');
        }
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Colors.green,
                    size: 30,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pedido #$pedidoId Realizado!',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Seu pedido foi registrado com sucesso e já está sendo preparado.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _mensagemPrevisaoEntrega,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.blue.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Divider(height: 20),
                  _buildReciboLinha(
                    'Valor Total:',
                    'R\$ ${reciboTotal.toStringAsFixed(2).replaceAll('.', ',')}',
                    destaque: true,
                  ),
                  const SizedBox(height: 6),
                  _buildReciboLinha(
                    'Pagamento:',
                    _formatarNomePagamento(_formaPagamento),
                  ),
                  const SizedBox(height: 6),
                  _buildReciboLinha(
                    'Entrega:',
                    _tipoEntrega == 'delivery' ? 'Domicílio' : 'Retirada',
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (context) => HomeScreen(
                          clienteId: _clienteIdEfetivo,
                          clienteNome: _clienteNome,
                          token: _tokenEfetivo,
                        ),
                      ),
                          (route) => false,
                    );
                  },
                  child: const Text(
                    'Voltar ao Início',
                    style: TextStyle(
                      color: Colors.grey,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaria,
                  ),
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (context) => HomeScreen(
                          clienteId: _clienteIdEfetivo,
                          clienteNome: _clienteNome,
                          token: _tokenEfetivo,
                        ),
                      ),
                          (route) => false,
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => ProfileScreen(
                          clienteId: _clienteIdEfetivo,
                          token: _tokenEfetivo,
                        ),
                      ),
                    );
                  },
                  child: const Text(
                    'Acompanhar Pedido',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          );
        }
      } else if (response.statusCode == 401) {
        // 🔒 SESSÃO EXPIRADA: Salva o carrinho atual para o cliente não perder os itens
        try {
          final prefs = await SharedPreferences.getInstance();
          final Map<String, int> carrinhoParaSalvar = widget.carrinho.map(
                (key, value) => MapEntry(key.toString(), value),
          );
          final String carrinhoJson = jsonEncode(carrinhoParaSalvar);
          await prefs.setString('carrinho_salvo', carrinhoJson);
          if (_clienteIdEfetivo > 0) {
            await prefs.setString(
              'carrinho_salvo_$_clienteIdEfetivo',
              carrinhoJson,
            );
          }
          await prefs.remove('token');
          await prefs.remove('auth_token');
        } catch (e) {
          debugPrint('Erro ao preservar carrinho antes do relogin: $e');
        }

        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Row(
                children: [
                  Icon(
                    Icons.lock_clock_rounded,
                    color: Colors.orange,
                    size: 28,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sessão Expirada',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              content: const Text(
                'Por segurança, sua sessão expirou após um período de inatividade.\n\nNão se preocupe: seus itens continuam salvos no carrinho! Faça login novamente para concluir a compra.',
                style: TextStyle(fontSize: 13, height: 1.35),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaria,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const AuthScreen()),
                            (route) => false,
                      );
                    },
                    child: const Text(
                      'Fazer Login Novamente',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
      } else {
        String mensagemErro = response.body;
        try {
          final erroJson = jsonDecode(utf8.decode(response.bodyBytes));
          if (erroJson is Map && erroJson['detail'] != null) {
            mensagemErro = erroJson['detail'].toString();
          }
        } catch (_) {}

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(mensagemErro),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('FALHA DE CONEXÃO: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _formatarNomePagamento(String codigo) {
    switch (codigo) {
      case 'pix':
        return 'PIX (Aprovação Imediata)';
      case 'cartao_credito':
        return 'Cartão de Crédito / Débito';
      case 'dinheiro':
      case 'Dinheiro':
        return 'Dinheiro na Entrega/Retirada';
      default:
        return codigo;
    }
  }

  Widget _buildReciboLinha(
      String rotulo,
      String valor, {
        bool destaque = false,
      }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            valor,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: destaque ? FontWeight.w900 : FontWeight.bold,
              color: destaque ? AppColors.primaria : Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}
