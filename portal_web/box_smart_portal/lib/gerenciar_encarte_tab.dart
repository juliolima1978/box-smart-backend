import 'dart:convert';
import 'package:flutter/gestures.dart';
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

  final ScrollController _categoriasScrollCtrl = ScrollController();

  final TextEditingController _tituloCtrl = TextEditingController(
    text: 'Jornal de Ofertas — Fim de Semana',
  );
  final TextEditingController _validadeCtrl = TextEditingController(
    text: 'Ofertas válidas enquanto durarem os estoques',
  );
  final TextEditingController _badgeCtrl = TextEditingController(
    text: 'Jornal de Ofertas Digital',
  );
  final TextEditingController _bannerTopoCtrl = TextEditingController();
  final TextEditingController _buscaCtrl = TextEditingController();

  String _temaSelecionado = 'classico_tescarollo';
  int? _categoriaFiltroId;
  bool _somentePromocoes = true;

  final Set<int> _produtosSelecionados = {};
  final Set<int> _produtosCapa = {};

  final List<dynamic> _temas = [
    {
      'chave': 'classico_tescarollo',
      'nome': 'Clássico Tescarollo',
      'sub': 'Verde Esmeralda & Dourado',
      'corPrimaria': const Color(0xFF1B5E20),
      'corDestaque': const Color(0xFFF59E0B),
    },
    {
      'chave': 'quinta_verde',
      'nome': 'Quinta Verde / Hortifruti',
      'sub': 'Verde Folha & Lima',
      'corPrimaria': const Color(0xFF15803D),
      'corDestaque': const Color(0xFFBEF264),
    },
    {
      'chave': 'churrasco_brasa',
      'nome': 'Churrasco & Bebidas',
      'sub': 'Carvão Escuro & Vermelho Brasa',
      'corPrimaria': const Color(0xFF18181B),
      'corDestaque': const Color(0xFFDC2626),
    },
    {
      'chave': 'super_tabloide',
      'nome': 'Super Tabloide Ofertas',
      'sub': 'Vermelho Varejo & Amarelo',
      'corPrimaria': const Color(0xFFB91C1C),
      'corDestaque': const Color(0xFFFACC15),
    },
  ];

  @override
  void initState() {
    super.initState();
    _carregarTudo();
  }

  @override
  void dispose() {
    _categoriasScrollCtrl.dispose();
    _tituloCtrl.dispose();
    _validadeCtrl.dispose();
    _badgeCtrl.dispose();
    _bannerTopoCtrl.dispose();
    _buscaCtrl.dispose();
    super.dispose();
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${widget.token}',
      };

  Future<http.Response> _buscarProdutosApi() async {
    final respBarra = await http.get(
      Uri.parse('${widget.baseUrl}/api/produtos/'),
      headers: _headers,
    );
    if (respBarra.statusCode == 200) return respBarra;
    return http.get(
      Uri.parse('${widget.baseUrl}/api/produtos'),
      headers: _headers,
    );
  }

  Future<void> _carregarTudo() async {
    setState(() => _carregando = true);
    try {
      final resps = await Future.wait([
        _buscarProdutosApi(),
        http.get(Uri.parse('${widget.baseUrl}/admin/categorias/'), headers: _headers),
        http.get(Uri.parse('${widget.baseUrl}/admin/secoes/'), headers: _headers),
      ]);

      if (resps[0].statusCode == 200) {
        final lista = jsonDecode(utf8.decode(resps[0].bodyBytes)) as List<dynamic>;
        _todosProdutos = lista.where((p) {
          final img = (p['imagem_url'] ?? '').toString().trim();
          final ativo = p['ativo'] ?? true;
          return ativo == true && img.startsWith('http');
        }).toList();
      } else {
        _aviso('Não foi possível carregar os produtos (${resps[0].statusCode}).', erro: true);
      }

      if (resps[1].statusCode == 200) {
        _categorias = jsonDecode(utf8.decode(resps[1].bodyBytes)) as List<dynamic>;
      }

      bool carregouSelecaoSalva = false;
      if (resps[2].statusCode == 200) {
        final secoes = jsonDecode(utf8.decode(resps[2].bodyBytes)) as List<dynamic>;
        Map<String, dynamic>? encarte;
        for (final s in secoes) {
          if (s is Map<String, dynamic> &&
              (s['tipo'] ?? '').toString().toLowerCase() == 'encarte_jornal') {
            encarte = s;
            break;
          }
        }

        if (encarte != null) {
          _encarteSecaoId = encarte['id'] as int?;
          _encarteAtivo = encarte['ativa'] == true;
          _tituloCtrl.text = (encarte['titulo'] ?? _tituloCtrl.text).toString();
          _validadeCtrl.text = (encarte['subtitulo'] ?? _validadeCtrl.text).toString();
          _badgeCtrl.text = (encarte['badge_texto'] ?? _badgeCtrl.text).toString();
          _bannerTopoCtrl.text = (encarte['banner_topo_url'] ?? '').toString();

          final ids = (encarte['produto_ids'] as List<dynamic>? ?? [])
              .map((e) => int.tryParse(e.toString()))
              .whereType<int>()
              .toList();

          if (ids.isNotEmpty) {
            carregouSelecaoSalva = true;
            _produtosSelecionados
              ..clear()
              ..addAll(ids);
          }

          final cardsImg = encarte['cards_imagem'] as List<dynamic>? ?? [];
          if (cardsImg.isNotEmpty && cardsImg.first is Map) {
            final cfg = cardsImg.first as Map;
            if (cfg['tema_arte'] != null) {
              _temaSelecionado = cfg['tema_arte'].toString();
            }
            if (cfg['validade_texto'] != null &&
                cfg['validade_texto'].toString().isNotEmpty) {
              _validadeCtrl.text = cfg['validade_texto'].toString();
            }
            final capas = (cfg['capa_produto_ids'] as List<dynamic>? ?? [])
                .map((e) => int.tryParse(e.toString()))
                .whereType<int>();
            _produtosCapa
              ..clear()
              ..addAll(capas);
          }
        }
      }

      if (!carregouSelecaoSalva) {
        _selecionarPromocoesAutomaticamente(notificar: false);
      }
    } catch (e) {
      _aviso('Erro ao carregar dados do jornal: $e', erro: true);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _selecionarPromocoesAutomaticamente({bool notificar = true}) {
    final idsPromocao = <int>[];
    for (final p in _todosProdutos) {
      final id = int.tryParse((p['id'] ?? '').toString());
      if (_ehProdutoPromocao(p) && id != null) {
        idsPromocao.add(id);
      }
    }
    setState(() {
      _somentePromocoes = true;
      _produtosSelecionados
        ..clear()
        ..addAll(idsPromocao);
      _produtosCapa.removeWhere((id) => !_produtosSelecionados.contains(id));
    });
    if (notificar) {
      _aviso('${idsPromocao.length} produtos em promoção selecionados automaticamente!');
    }
  }

  bool _ehProdutoPromocao(dynamic p) {
    final preco = double.tryParse((p['preco'] ?? 0).toString()) ?? 0;
    final clube = double.tryParse((p['preco_clube'] ?? 0).toString()) ?? 0;
    final destaque = p['destaque'] == true || p['mais_vendido'] == true;
    return (clube > 0 && clube < preco) || destaque;
  }

  int _contarProdutosNaCategoria(int? catId) {
    return _todosProdutos.where((p) {
      if (_somentePromocoes && !_ehProdutoPromocao(p)) return false;
      if (catId != null && p['categoria_id']?.toString() != catId.toString()) {
        return false;
      }
      return true;
    }).length;
  }

  List<dynamic> get _produtosFiltrados {
    final termo = _buscaCtrl.text.trim().toLowerCase();
    return _todosProdutos.where((p) {
      if (_somentePromocoes && !_ehProdutoPromocao(p)) return false;
      if (_categoriaFiltroId != null &&
          p['categoria_id']?.toString() != _categoriaFiltroId.toString()) {
        return false;
      }
      if (termo.isNotEmpty) {
        final nome = (p['nome'] ?? '').toString().toLowerCase();
        if (!nome.contains(termo)) return false;
      }
      return true;
    }).toList();
  }

  Map<String, dynamic> get _temaAtual {
    final encontrado = _temas.firstWhere(
      (t) => t['chave'].toString() == _temaSelecionado,
      orElse: () => _temas.first,
    );
    return Map<String, dynamic>.from(encontrado as Map);
  }

  Future<void> _salvarEncarte({required bool publicar}) async {
    if (publicar && _produtosSelecionados.isEmpty) {
      _aviso('Selecione ao menos 1 produto para publicar o Jornal de Ofertas.', erro: true);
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

      final payload = {
        'titulo': _tituloCtrl.text.trim().isEmpty
            ? 'Jornal de Ofertas'
            : _tituloCtrl.text.trim(),
        'subtitulo': _validadeCtrl.text.trim(),
        'badge_texto': _badgeCtrl.text.trim().isEmpty
            ? 'Jornal de Ofertas Digital'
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
          _encarteSecaoId = body['secao_id'] as int?;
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

    final tema = _temaAtual;
    final corPrimaria = tema['corPrimaria'] as Color;
    final corDestaque = tema['corDestaque'] as Color;
    final filtrados = _produtosFiltrados;
    final totalTodos = _contarProdutosNaCategoria(null);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B5E20).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.newspaper, color: Color(0xFF1B5E20), size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Gerador de Jornal / Encarte Digital',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Selecione os produtos em promoção, escolha o tema visual e publique no site.',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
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
                    color: _encarteAtivo ? Colors.green : Colors.grey.shade400,
                  ),
                ),
                child: Text(
                  _encarteAtivo
                      ? '● NO AR NO SITE (${_produtosSelecionados.length} itens)'
                      : '○ RASCUNHO / INATIVO',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _encarteAtivo ? Colors.green.shade800 : Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 6,
                  child: Container(
                    padding: const EdgeInsets.all(16),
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
                            Expanded(
                              child: TextField(
                                controller: _buscaCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: 'Buscar produto em oferta...',
                                  prefixIcon: const Icon(Icons.search, size: 20),
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilterChip(
                              label: const Text('Só em Promoção'),
                              selected: _somentePromocoes,
                              onSelected: (v) => setState(() => _somentePromocoes = v),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        Listener(
                          onPointerSignal: (event) {
                            if (event is PointerScrollEvent &&
                                _categoriasScrollCtrl.hasClients) {
                              final destino = (_categoriasScrollCtrl.offset +
                                      event.scrollDelta.dy)
                                  .clamp(
                                0.0,
                                _categoriasScrollCtrl.position.maxScrollExtent,
                              );
                              _categoriasScrollCtrl.jumpTo(destino);
                            }
                          },
                          child: Scrollbar(
                            controller: _categoriasScrollCtrl,
                            thumbVisibility: true,
                            interactive: true,
                            child: SingleChildScrollView(
                              controller: _categoriasScrollCtrl,
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  ChoiceChip(
                                    label: Text('Todos ($totalTodos)'),
                                    selected: _categoriaFiltroId == null,
                                    onSelected: (_) =>
                                        setState(() => _categoriaFiltroId = null),
                                  ),
                                  const SizedBox(width: 6),
                                  ..._categorias.map((c) {
                                    final catId = int.tryParse(c['id'].toString());
                                    final qtdCat = _contarProdutosNaCategoria(catId);
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ChoiceChip(
                                        label: Text('${c['nome']} ($qtdCat)'),
                                        selected: _categoriaFiltroId == catId,
                                        onSelected: (_) => setState(() {
                                          _categoriaFiltroId =
                                              _categoriaFiltroId == catId ? null : catId;
                                        }),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),

                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${filtrados.length} produtos listados • ${_produtosSelecionados.length} no jornal',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _selecionarPromocoesAutomaticamente(),
                                  icon: const Icon(Icons.auto_awesome, size: 15),
                                  label: const Text('Puxar ofertas'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF1B5E20),
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      for (final p in filtrados) {
                                        final id = int.tryParse((p['id'] ?? '').toString());
                                        if (id != null) _produtosSelecionados.add(id);
                                      }
                                    });
                                  },
                                  child: const Text('Marcar todos'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _produtosSelecionados.clear();
                                      _produtosCapa.clear();
                                    });
                                  },
                                  child: const Text('Limpar'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Divider(height: 12),

                        Expanded(
                          child: filtrados.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.local_offer_outlined,
                                          size: 38, color: Colors.grey.shade400),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Nenhum produto encontrado para este filtro.',
                                        style: TextStyle(color: Colors.grey.shade600),
                                      ),
                                      if (_somentePromocoes) ...[
                                        const SizedBox(height: 6),
                                        TextButton(
                                          onPressed: () =>
                                              setState(() => _somentePromocoes = false),
                                          child: const Text('Mostrar todos os produtos ativos'),
                                        ),
                                      ],
                                    ],
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: filtrados.length,
                                  separatorBuilder: (_, _) => const Divider(height: 1),
                                  itemBuilder: (context, idx) {
                                    final p = filtrados[idx];
                                    final id = int.tryParse((p['id'] ?? '').toString()) ?? 0;
                                    final selecionado = _produtosSelecionados.contains(id);
                                    final naCapa = _produtosCapa.contains(id);
                                    final preco =
                                        double.tryParse((p['preco'] ?? 0).toString()) ?? 0;
                                    final clube =
                                        double.tryParse((p['preco_clube'] ?? 0).toString()) ?? 0;
                                    final temClube = clube > 0 && clube < preco;

                                    return ListTile(
                                      dense: true,
                                      leading: Checkbox(
                                        value: selecionado,
                                        activeColor: const Color(0xFF1B5E20),
                                        onChanged: (v) {
                                          setState(() {
                                            if (v == true) {
                                              _produtosSelecionados.add(id);
                                            } else {
                                              _produtosSelecionados.remove(id);
                                              _produtosCapa.remove(id);
                                            }
                                          });
                                        },
                                      ),
                                      title: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(6),
                                            child: Image.network(
                                              p['imagem_url'].toString(),
                                              width: 38,
                                              height: 38,
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, _, _) =>
                                                  const Icon(Icons.image_not_supported),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  p['nome'].toString(),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                                ),
                                                Text(
                                                  temClube
                                                      ? 'De R\$ ${preco.toStringAsFixed(2)} por R\$ ${clube.toStringAsFixed(2)}'
                                                      : 'R\$ ${preco.toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: temClube
                                                        ? Colors.green.shade800
                                                        : Colors.grey.shade700,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      trailing: Tooltip(
                                        message: 'Destacar na Capa do Jornal',
                                        child: IconButton(
                                          icon: Icon(
                                            naCapa ? Icons.star : Icons.star_border,
                                            color: naCapa ? Colors.amber.shade700 : Colors.grey,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              if (!selecionado) _produtosSelecionados.add(id);
                                              if (naCapa) {
                                                _produtosCapa.remove(id);
                                              } else {
                                                _produtosCapa.add(id);
                                              }
                                            });
                                          },
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                Expanded(
                  flex: 5,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '1. Escolha a Arte / Tema Visual',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 10),

                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.5,
                            children: _temas.map((t) {
                              final chave = t['chave'].toString();
                              final ativo = chave == _temaSelecionado;
                              final c1 = t['corPrimaria'] as Color;
                              final c2 = t['corDestaque'] as Color;
                              return InkWell(
                                onTap: () => setState(() => _temaSelecionado = chave),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: ativo ? c1 : Colors.grey.shade300,
                                      width: ativo ? 2.2 : 1,
                                    ),
                                    color: ativo ? c1.withValues(alpha: 0.06) : Colors.white,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: c1,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: c2, width: 3),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              t['nome'].toString(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                            Text(
                                              t['sub'].toString(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),

                          const Text(
                            '2. Textos e Capa da Edição',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _tituloCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Título do Jornal',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _validadeCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Texto de Validade',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _bannerTopoCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'URL de Arte de Topo Personalizada (Opcional)',
                              hintText: 'https://...',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 16),

                          const Text(
                            '3. Prévia do Cabeçalho no Site',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: corPrimaria,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: corDestaque,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _badgeCtrl.text.isEmpty
                                        ? 'JORNAL DE OFERTAS'
                                        : _badgeCtrl.text.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      color: corDestaque.computeLuminance() > 0.5
                                          ? Colors.black87
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _tituloCtrl.text.isEmpty
                                      ? 'Jornal de Ofertas'
                                      : _tituloCtrl.text,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_produtosSelecionados.length} ofertas • ${_produtosCapa.length} destaques de capa',
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1B5E20),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: _salvando ? null : () => _salvarEncarte(publicar: true),
                              icon: const Icon(Icons.publish),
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
                                icon: const Icon(Icons.visibility_off),
                                label: const Text('Tirar Jornal do Ar'),
                              ),
                            ),
                          ],
                        ],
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