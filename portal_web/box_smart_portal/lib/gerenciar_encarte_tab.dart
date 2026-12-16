import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class GerenciarEncarteTab extends StatefulWidget {
  final String baseUrl;
  final String token;

  const GerenciarEncarteTab({
    super.key,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<GerenciarEncarteTab> createState() => _GerenciarEncarteTabState();
}

class _GerenciarEncarteTabState extends State<GerenciarEncarteTab> {
  bool _carregando = true;
  bool _salvando = false;

  List<dynamic> _todosProdutos = [];
  List<dynamic> _categorias = [];
  int? _encarteSecaoId;
  bool _encarteAtivo = false;

  final TextEditingController _tituloCtrl = TextEditingController(
    text: 'Jornal de Ofertas - Fim de Semana',
  );
  final TextEditingController _validadeCtrl = TextEditingController(
    text: 'Ofertas válidas enquanto durarem os estoques',
  );
  final TextEditingController _badgeCtrl = TextEditingController(
    text: 'Super Ofertas da Semana',
  );
  final TextEditingController _bannerTopoCtrl = TextEditingController();
  final TextEditingController _rodapeLegalCtrl = TextEditingController(
    text: 'Nos reservamos o direito de limitar a quantidade de produtos por compra/cliente. Fotos meramente ilustrativas. Não vendemos no atacado. Ofertas válidas enquanto durar o estoque.',
  );
  final TextEditingController _buscaCtrl = TextEditingController();

  String _temaSelecionado = 'classico_tescarollo';
  int? _categoriaFiltroId;
  bool _somentePromocoes = true;

  final Set<int> _produtosSelecionados = {};
  final Set<int> _produtosCapa = {};
  final Map<int, String> _selosProdutos = {};

  final List<dynamic> _temas = const [
    {
      'chave': 'classico_tescarollo',
      'nome': 'Clássico Tescarollo',
      'sub': 'Verde Esmeralda & Dourado',
      'corPrimaria': Color(0xFF1B5E20),
      'corDestaque': Color(0xFFF59E0B),
    },
    {
      'chave': 'quinta_verde',
      'nome': 'Feira Bem-Estar / Hortifruti',
      'sub': 'Verde Folha & Lima',
      'corPrimaria': Color(0xFF15803D),
      'corDestaque': Color(0xFFBEF264),
    },
    {
      'chave': 'churrasco_brasa',
      'nome': 'Açougue & Churrasco',
      'sub': 'Vermelho Brasa & Amarelo Ouro',
      'corPrimaria': Color(0xFF991B1B),
      'corDestaque': Color(0xFFFACC15),
    },
    {
      'chave': 'super_tabloide',
      'nome': 'Super Tabloide Fim de Semana',
      'sub': 'Vermelho Varejo & Amarelo',
      'corPrimaria': Color(0xFFB91C1C),
      'corDestaque': Color(0xFFFACC15),
    },
  ];

  static const List<String> _selosSugeridos = [
    '',
    'LEVE 12 PAGUE 10',
    'LEVE 6 PAGUE 5',
    'OFERTA RELÂMPAGO',
    'IMPERDÍVEL',
    'PREÇO DE ATACADO',
  ];

  @override
  void initState() {
    super.initState();
    _carregarTudo();
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _validadeCtrl.dispose();
    _badgeCtrl.dispose();
    _bannerTopoCtrl.dispose();
    _rodapeLegalCtrl.dispose();
    _buscaCtrl.dispose();
    super.dispose();
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${widget.token}',
      };

  Map<String, dynamic> get _temaAtual {
    return _temas.firstWhere(
      (t) => t['chave'] == _temaSelecionado,
      orElse: () => _temas.first,
    );
  }

  double _parseDouble(dynamic valor) {
    if (valor == null) return 0.0;
    return double.tryParse(valor.toString().replaceAll(',', '.')) ?? 0.0;
  }

  bool _ehPromocao(dynamic p) {
    if (p is! Map) return false;
    final preco = _parseDouble(p['preco']);
    final precoClube = _parseDouble(p['preco_clube']);
    final temClube = precoClube > 0 && precoClube < preco;
    final destaque = p['destaque'] == true || p['mais_vendido'] == true;
    return temClube || destaque;
  }

  Future<void> _carregarTudo() async {
    setState(() => _carregando = true);
    try {
      final resps = await Future.wait([
        http.get(Uri.parse('${widget.baseUrl}/admin/produtos/'), headers: _headers),
        http.get(Uri.parse('${widget.baseUrl}/admin/categorias/'), headers: _headers),
        http.get(Uri.parse('${widget.baseUrl}/admin/secoes/'), headers: _headers),
      ]);

      final List<dynamic> produtos = resps[0].statusCode == 200
          ? List<dynamic>.from(jsonDecode(resps[0].body) ?? [])
          : [];
      final List<dynamic> categorias = resps[1].statusCode == 200
          ? List<dynamic>.from(jsonDecode(resps[1].body) ?? [])
          : [];
      final List<dynamic> secoes = resps[2].statusCode == 200
          ? List<dynamic>.from(jsonDecode(resps[2].body) ?? [])
          : [];

      Map<String, dynamic>? encarteExistente;
      for (final s in secoes) {
        if (s is Map && (s['tipo']?.toString().toLowerCase() == 'encarte_jornal')) {
          encarteExistente = Map<String, dynamic>.from(s);
          break;
        }
      }

      if (mounted) {
        setState(() {
          _todosProdutos = produtos.where((p) => p is Map && p['ativo'] != false).toList();
          _categorias = categorias;

          if (encarteExistente != null) {
            _encarteSecaoId = int.tryParse(encarteExistente['id']?.toString() ?? '');
            _encarteAtivo = encarteExistente['ativa'] == true;
            _tituloCtrl.text = (encarteExistente['titulo'] ?? _tituloCtrl.text).toString();
            if ((encarteExistente['subtitulo'] ?? '').toString().isNotEmpty) {
              _validadeCtrl.text = encarteExistente['subtitulo'].toString();
            }
            if ((encarteExistente['badge_texto'] ?? '').toString().isNotEmpty) {
              _badgeCtrl.text = encarteExistente['badge_texto'].toString();
            }
            _bannerTopoCtrl.text = (encarteExistente['banner_topo_url'] ?? '').toString();

            final rawProds = encarteExistente['produtos'];
            if (rawProds is List) {
              _produtosSelecionados.clear();
              for (final item in rawProds) {
                final pid = item is Map
                    ? int.tryParse(item['id']?.toString() ?? '')
                    : int.tryParse(item?.toString() ?? '');
                if (pid != null) _produtosSelecionados.add(pid);
              }
            }

            final rawCards = encarteExistente['cards_imagem'];
            Map<String, dynamic>? cfg;
            if (rawCards is List && rawCards.isNotEmpty && rawCards.first is Map) {
              cfg = Map<String, dynamic>.from(rawCards.first as Map);
            } else if (rawCards is Map) {
              cfg = Map<String, dynamic>.from(rawCards);
            }

            if (cfg != null) {
              if (cfg['tema_arte'] != null) {
                _temaSelecionado = cfg['tema_arte'].toString();
              }
              if ((cfg['validade_texto'] ?? '').toString().isNotEmpty) {
                _validadeCtrl.text = cfg['validade_texto'].toString();
              }
              if ((cfg['rodape_legal'] ?? '').toString().isNotEmpty) {
                _rodapeLegalCtrl.text = cfg['rodape_legal'].toString();
              }
              if (cfg['capa_produto_ids'] is List) {
                _produtosCapa.clear();
                for (final idRaw in (cfg['capa_produto_ids'] as List)) {
                  final cid = int.tryParse(idRaw?.toString() ?? '');
                  if (cid != null) _produtosCapa.add(cid);
                }
              }
              if (cfg['selos_produtos'] is Map) {
                _selosProdutos.clear();
                (cfg['selos_produtos'] as Map).forEach((k, v) {
                  final pid = int.tryParse(k.toString());
                  final txt = v?.toString().trim() ?? '';
                  if (pid != null && txt.isNotEmpty) {
                    _selosProdutos[pid] = txt;
                  }
                });
              }
            }
          } else {
            _produtosSelecionados.clear();
            for (final p in _todosProdutos) {
              if (_ehPromocao(p)) {
                final pid = int.tryParse(p['id']?.toString() ?? '');
                if (pid != null) _produtosSelecionados.add(pid);
              }
            }
          }

          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _carregando = false);
        _aviso('Erro ao carregar dados do jornal: $e', erro: true);
      }
    }
  }

  List<dynamic> get _produtosFiltrados {
    final termo = _buscaCtrl.text.trim().toLowerCase();
    return _todosProdutos.where((p) {
      if (p is! Map) return false;
      if (_somentePromocoes && !_ehPromocao(p)) return false;
      if (_categoriaFiltroId != null) {
        final catId = int.tryParse(p['categoria_id']?.toString() ?? '');
        if (catId != _categoriaFiltroId) return false;
      }
      if (termo.isNotEmpty) {
        final nome = (p['nome'] ?? '').toString().toLowerCase();
        if (!nome.contains(termo)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _editarSeloProduto(int prodId, String nomeProduto) async {
    final ctrl = TextEditingController(text: _selosProdutos[prodId] ?? '');
    final resultado = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Selo Promocional',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nomeProduto,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLength: 22,
                decoration: const InputDecoration(
                  labelText: 'Texto do selo (opcional)',
                  hintText: 'Ex: LEVE 12 PAGUE 10',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _selosSugeridos.where((s) => s.isNotEmpty).map((sugestao) {
                  return ActionChip(
                    label: Text(sugestao, style: const TextStyle(fontSize: 11)),
                    onPressed: () => ctrl.text = sugestao,
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Remover Selo'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (resultado != null && mounted) {
      setState(() {
        if (resultado.isEmpty) {
          _selosProdutos.remove(prodId);
        } else {
          _selosProdutos[prodId] = resultado.toUpperCase();
        }
      });
    }
  }

  Future<void> _salvarEncarte({required bool publicar}) async {
    if (publicar && _produtosSelecionados.isEmpty) {
      _aviso('Selecione pelo menos 1 produto antes de publicar o jornal.', erro: true);
      return;
    }

    setState(() => _salvando = true);
    try {
      final tema = _temaAtual;
      final corPrimariaHex =
          '#${(tema['corPrimaria'] as Color).toARGB32().toRadixString(16).substring(2).toUpperCase()}';
      final corDestaqueHex =
          '#${(tema['corDestaque'] as Color).toARGB32().toRadixString(16).substring(2).toUpperCase()}';

      final capasValidas = _produtosCapa
          .where((id) => _produtosSelecionados.contains(id))
          .toList();

      final Map<String, String> selosValidos = {};
      _selosProdutos.forEach((pid, texto) {
        if (_produtosSelecionados.contains(pid) && texto.trim().isNotEmpty) {
          selosValidos[pid.toString()] = texto.trim();
        }
      });

      final payload = {
        'titulo': _tituloCtrl.text.trim().isEmpty
            ? 'Jornal de Ofertas'
            : _tituloCtrl.text.trim(),
        'subtitulo': _validadeCtrl.text.trim(),
        'badge_texto': _badgeCtrl.text.trim().isEmpty
            ? 'Super Ofertas da Semana'
            : _badgeCtrl.text.trim(),
        'tipo': 'encarte_jornal',
        'ordem': 0,
        'ativa': publicar,
        'canal': 'site',
        'banner_topo_url': _bannerTopoCtrl.text.trim().isEmpty
            ? null
            : _bannerTopoCtrl.text.trim(),
        'cor_fundo': corPrimariaHex,
        'cor_destaque': corDestaqueHex,
        'produto_ids': _produtosSelecionados.toList(),
        'cards_imagem': [
          {
            'tema_arte': _temaSelecionado,
            'capa_produto_ids': capasValidas,
            'validade_texto': _validadeCtrl.text.trim(),
            'selos_produtos': selosValidos,
            'rodape_legal': _rodapeLegalCtrl.text.trim(),
          }
        ],
      };

      final http.Response resp;
      if (_encarteSecaoId != null) {
        resp = await http.put(
          Uri.parse('${widget.baseUrl}/admin/secoes/$_encarteSecaoId'),
          headers: _headers,
          body: jsonEncode(payload),
        );
      } else {
        resp = await http.post(
          Uri.parse('${widget.baseUrl}/admin/secoes/'),
          headers: _headers,
          body: jsonEncode(payload),
        );
      }

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        if (_encarteSecaoId == null) {
          final body = jsonDecode(resp.body);
          _encarteSecaoId = int.tryParse(body['secao_id']?.toString() ?? '');
        }
        setState(() => _encarteAtivo = publicar);
        _aviso(
          publicar
              ? 'Jornal de Ofertas publicado no site com ${_produtosSelecionados.length} produtos!'
              : 'Jornal de Ofertas retirado do ar.',
        );
      } else {
        _aviso('Erro ao salvar jornal (${resp.statusCode}): ${resp.body}', erro: true);
      }
    } catch (e) {
      _aviso('Falha de conexão: $e', erro: true);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  void _aviso(String msg, {bool erro = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: erro ? Colors.red.shade700 : const Color(0xFF1B5E20),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator());
    }

    final filtrados = _produtosFiltrados;
    final tema = _temaAtual;
    final Color corPrimaria = tema['corPrimaria'] as Color;
    final Color corDestaque = tema['corDestaque'] as Color;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cabeçalho da Aba
          Row(
            children: [
              const Icon(Icons.newspaper_rounded, size: 28, color: Color(0xFF1B5E20)),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jornal de Ofertas (Tabloide Digital)',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Monte a edição com visual de encarte, destaque itens na capa e publique no site',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _encarteAtivo ? Colors.green.shade50 : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _encarteAtivo ? Colors.green.shade400 : Colors.grey.shade400,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.circle,
                      size: 10,
                      color: _encarteAtivo ? Colors.green.shade700 : Colors.grey,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _encarteAtivo ? 'NO AR NO SITE' : 'RASCUNHO / OCULTO',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _encarteAtivo ? Colors.green.shade900 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Corpo em 2 Colunas: Seleção de Ofertas (Esquerda) + Arte e Publicação (Direita)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // COLUNA 1: Produtos em Oferta
                Expanded(
                  flex: 3,
                  child: Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: Colors.grey.shade200),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _buscaCtrl,
                                  onChanged: (_) => setState(() {}),
                                  decoration: InputDecoration(
                                    hintText: 'Buscar produto por nome...',
                                    prefixIcon: const Icon(Icons.search, size: 18),
                                    isDense: true,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              DropdownButton<int?>(
                                value: _categoriaFiltroId,
                                hint: const Text('Departamento'),
                                items: [
                                  const DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text('Todos Departamentos'),
                                  ),
                                  ..._categorias.map((c) {
                                    final cid = int.tryParse(c['id']?.toString() ?? '');
                                    return DropdownMenuItem<int?>(
                                      value: cid,
                                      child: Text((c['nome'] ?? '').toString()),
                                    );
                                  }),
                                ],
                                onChanged: (val) => setState(() => _categoriaFiltroId = val),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FilterChip(
                                label: const Text('Somente ofertas (Box Prime / Destaque)'),
                                selected: _somentePromocoes,
                                onSelected: (v) => setState(() => _somentePromocoes = v),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  setState(() {
                                    for (final p in filtrados) {
                                      final pid = int.tryParse(p['id']?.toString() ?? '');
                                      if (pid != null) _produtosSelecionados.add(pid);
                                    }
                                  });
                                },
                                icon: const Icon(Icons.select_all, size: 16),
                                label: const Text('Marcar visíveis'),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _produtosSelecionados.clear();
                                    _produtosCapa.clear();
                                  });
                                },
                                icon: const Icon(Icons.deselect, size: 16),
                                label: const Text('Limpar seleção'),
                              ),
                              Text(
                                '${_produtosSelecionados.length} selecionados • ${_produtosCapa.length}/4 na capa',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1B5E20),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 16),
                          Expanded(
                            child: ListView.separated(
                              itemCount: filtrados.length,
                              separatorBuilder: (_, _) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final p = filtrados[index];
                                final pid = int.tryParse(p['id']?.toString() ?? '') ?? 0;
                                final selecionado = _produtosSelecionados.contains(pid);
                                final naCapa = _produtosCapa.contains(pid);
                                final preco = _parseDouble(p['preco']);
                                final precoClube = _parseDouble(p['preco_clube']);
                                final temClube = precoClube > 0 && precoClube < preco;
                                final seloAtual = _selosProdutos[pid] ?? '';

                                return ListTile(
                                  dense: true,
                                  leading: Checkbox(
                                    value: selecionado,
                                    activeColor: const Color(0xFF1B5E20),
                                    onChanged: (v) {
                                      setState(() {
                                        if (v == true) {
                                          _produtosSelecionados.add(pid);
                                        } else {
                                          _produtosSelecionados.remove(pid);
                                          _produtosCapa.remove(pid);
                                        }
                                      });
                                    },
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          (p['nome'] ?? '').toString(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      if (seloAtual.isNotEmpty)
                                        Container(
                                          margin: const EdgeInsets.only(left: 6),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.red.shade600,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            seloAtual,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  subtitle: Text(
                                    temClube
                                        ? 'De R\$ ${preco.toStringAsFixed(2)} por R\$ ${precoClube.toStringAsFixed(2)} (Box Prime)'
                                        : 'R\$ ${preco.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: temClube ? Colors.green.shade800 : Colors.black54,
                                      fontWeight: temClube ? FontWeight.w600 : FontWeight.normal,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Selo promocional (ex: Leve 12 Pague 10)',
                                        icon: Icon(
                                          Icons.local_offer_outlined,
                                          size: 18,
                                          color: seloAtual.isNotEmpty
                                              ? Colors.red.shade700
                                              : Colors.grey,
                                        ),
                                        onPressed: () =>
                                            _editarSeloProduto(pid, (p['nome'] ?? '').toString()),
                                      ),
                                      IconButton(
                                        tooltip: naCapa
                                            ? 'Remover destaque de capa'
                                            : 'Destacar na capa (máx. 4)',
                                        icon: Icon(
                                          naCapa ? Icons.star_rounded : Icons.star_border_rounded,
                                          color: naCapa ? Colors.amber.shade700 : Colors.grey,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            if (naCapa) {
                                              _produtosCapa.remove(pid);
                                            } else {
                                              if (_produtosCapa.length >= 4) {
                                                _aviso(
                                                  'Você pode destacar até 4 produtos na capa.',
                                                  erro: true,
                                                );
                                                return;
                                              }
                                              _produtosSelecionados.add(pid);
                                              _produtosCapa.add(pid);
                                            }
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // COLUNA 2: Tema Tabloide, Prévia ao Vivo e Publicação
                Expanded(
                  flex: 2,
                  child: SingleChildScrollView(
                    child: Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Identidade Visual do Tabloide',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 10),

                            // Mini-Prévia Editorial Estilo Folheto
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F5F2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    color: corPrimaria,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: corDestaque,
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                _badgeCtrl.text.isEmpty
                                                    ? 'SUPER OFERTAS'
                                                    : _badgeCtrl.text.toUpperCase(),
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w900,
                                                  color: Colors.black87,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  _validadeCtrl.text,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                    color: corPrimaria,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          _tituloCtrl.text.isEmpty
                                              ? 'JORNAL DE OFERTAS'
                                              : _tituloCtrl.text.toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Exemplo de Célula Tabloide com Etiqueta de Varejo
                                  Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.grey.shade300),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'Exemplo de quadro no jornal',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  color: corPrimaria,
                                                  child: Text(
                                                    'OFERTA EXCLUSIVA BOX PRIME',
                                                    style: TextStyle(
                                                      fontSize: 8,
                                                      fontWeight: FontWeight.w900,
                                                      color: corDestaque,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'R\$',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w900,
                                                  color: corPrimaria,
                                                ),
                                              ),
                                              Text(
                                                '19',
                                                style: TextStyle(
                                                  fontSize: 24,
                                                  height: 1,
                                                  fontWeight: FontWeight.w900,
                                                  color: corPrimaria,
                                                ),
                                              ),
                                              Text(
                                                ',90',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w900,
                                                  color: corPrimaria,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Seletor dos 4 Temas
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _temas.map((t) {
                                final ativo = t['chave'] == _temaSelecionado;
                                return ChoiceChip(
                                  label: Text(
                                    t['nome'].toString(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: ativo ? Colors.white : Colors.black87,
                                    ),
                                  ),
                                  selected: ativo,
                                  selectedColor: t['corPrimaria'] as Color,
                                  onSelected: (_) =>
                                      setState(() => _temaSelecionado = t['chave'].toString()),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 14),

                            TextField(
                              controller: _tituloCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Título da Edição',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),

                            TextField(
                              controller: _badgeCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Chamada de Topo',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),

                            TextField(
                              controller: _validadeCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Texto de Vigência / Validade',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),

                            TextField(
                              controller: _bannerTopoCtrl,
                              decoration: const InputDecoration(
                                labelText: 'URL Arte de Capa Personalizada (opcional)',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),

                            TextField(
                              controller: _rodapeLegalCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Texto Legal de Rodapé do Tabloide',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 16),

                            SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B5E20),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: _salvando ? null : () => _salvarEncarte(publicar: true),
                                icon: const Icon(Icons.publish_rounded),
                                label: Text(
                                  _salvando ? 'Publicando...' : 'Publicar Jornal no Site',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            if (_encarteAtivo) ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red.shade700,
                                  ),
                                  onPressed:
                                      _salvando ? null : () => _salvarEncarte(publicar: false),
                                  icon: const Icon(Icons.visibility_off_outlined, size: 18),
                                  label: const Text('Tirar Jornal do Ar'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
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
}