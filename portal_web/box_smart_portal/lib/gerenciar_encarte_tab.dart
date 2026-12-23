import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:http/http.dart' as http;

import 'encarte_download_stub.dart'
    if (dart.library.html) 'encarte_download_web.dart'
    if (dart.library.io) 'encarte_download_io.dart';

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
  int _abaMobile = 0;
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

  List<dynamic> _obterProdutosDestaqueArte() {
    final selecionadosLista = _todosProdutos.where((p) {
      final id = int.tryParse((p['id'] ?? '').toString());
      return id != null && _produtosSelecionados.contains(id);
    }).toList();

    final capasLista = selecionadosLista.where((p) {
      final id = int.tryParse((p['id'] ?? '').toString());
      return id != null && _produtosCapa.contains(id);
    }).toList();

    final restoLista = selecionadosLista.where((p) {
      final id = int.tryParse((p['id'] ?? '').toString());
      return id == null || !_produtosCapa.contains(id);
    }).toList();

    return [...capasLista, ...restoLista].take(6).toList();
  }

  Future<void> _abrirGeradorArtePng() async {
    if (_produtosSelecionados.isEmpty) {
      _aviso('Selecione ao menos 1 produto para gerar a arte do jornal.', erro: true);
      return;
    }

    final candidatos = _obterProdutosDestaqueArte();
    final tema = _temaAtual;

    await showDialog<void>(
      context: context,
      builder: (ctx) => _DialogGeradorArtePng(
        baseUrl: widget.baseUrl,
        titulo: _tituloCtrl.text.trim().isEmpty
            ? 'Jornal de Ofertas'
            : _tituloCtrl.text.trim(),
        validade: _validadeCtrl.text.trim(),
        badge: _badgeCtrl.text.trim().isEmpty
            ? 'JORNAL DE OFERTAS'
            : _badgeCtrl.text.trim(),
        corPrimaria: tema['corPrimaria'] as Color,
        corDestaque: tema['corDestaque'] as Color,
        produtosCandidatos: candidatos,
        totalOfertasEdicao: _produtosSelecionados.length,
        onAviso: _aviso,
      ),
    );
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
        'canal': 'ambos',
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
    final bool isMobileLayout = MediaQuery.sizeOf(context).width < 700;

    final Widget headerBadge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobileLayout ? 10 : 12,
        vertical: isMobileLayout ? 4 : 6,
      ),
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
          fontSize: isMobileLayout ? 11 : 12,
          fontWeight: FontWeight.bold,
          color: _encarteAtivo ? Colors.green.shade800 : Colors.grey.shade700,
        ),
      ),
    );

    final Widget headerInfoRow = Row(
      children: [
        Container(
          padding: EdgeInsets.all(isMobileLayout ? 8 : 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1B5E20).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.newspaper,
            color: const Color(0xFF1B5E20),
            size: isMobileLayout ? 22 : 26,
          ),
        ),
        SizedBox(width: isMobileLayout ? 10 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Gerador de Jornal / Encarte Digital',
                style: TextStyle(
                  fontSize: isMobileLayout ? 16.5 : 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Selecione os produtos em promoção, gere a arte PNG para WhatsApp/Instagram e publique no site.',
                style: TextStyle(
                  fontSize: isMobileLayout ? 12 : 13,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
        if (!isMobileLayout) headerBadge,
      ],
    );

    return Padding(
      padding: EdgeInsets.all(isMobileLayout ? 10 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headerInfoRow,
          if (isMobileLayout) ...[
            const SizedBox(height: 8),
            headerBadge,
          ],
          SizedBox(height: isMobileLayout ? 10 : 16),

          if (isMobileLayout) ...[
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _abaMobile = 0),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                        decoration: BoxDecoration(
                          color: _abaMobile == 0 ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: _abaMobile == 0
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          '1. Produtos (${_produtosSelecionados.length})',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: _abaMobile == 0 ? FontWeight.bold : FontWeight.w500,
                            color: _abaMobile == 0
                                ? const Color(0xFF1B5E20)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _abaMobile = 1),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                        decoration: BoxDecoration(
                          color: _abaMobile == 1 ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: _abaMobile == 1
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          '2. Arte & Publicar',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: _abaMobile == 1 ? FontWeight.bold : FontWeight.w500,
                            color: _abaMobile == 1
                                ? const Color(0xFF1B5E20)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          Expanded(
            child: Flex(
              direction: isMobileLayout ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: isMobileLayout
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.start,
              children: [
                if (!isMobileLayout || _abaMobile == 0)
                Expanded(
                  flex: 6,
                  child: Container(
                    padding: EdgeInsets.all(isMobileLayout ? 10 : 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isMobileLayout)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextField(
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
                              const SizedBox(height: 8),
                              FilterChip(
                                label: const Text('Só em Promoção'),
                                selected: _somentePromocoes,
                                onSelected: (v) => setState(() => _somentePromocoes = v),
                              ),
                            ],
                          )
                        else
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
                            Wrap(
                              spacing: 2,
                              runSpacing: 0,
                              crossAxisAlignment: WrapCrossAlignment.center,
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
                                        message: 'Destacar na Capa do Jornal e na Arte PNG',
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
                if (!isMobileLayout)
                const SizedBox(width: 16),

                if (!isMobileLayout || _abaMobile == 1)
                Expanded(
                  flex: 5,
                  child: Container(
                    padding: EdgeInsets.all(isMobileLayout ? 10 : 16),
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

                          LayoutBuilder(
                            builder: (context, temaConstraints) {
                              final bool empilharTemas = temaConstraints.maxWidth < 460;
                              final List<Widget> cardsTemas = _temas.map((t) {
                                final chave = t['chave'].toString();
                                final ativo = chave == _temaSelecionado;
                                final c1 = t['corPrimaria'] as Color;
                                final c2 = t['corDestaque'] as Color;
                                return InkWell(
                                  onTap: () => setState(() => _temaSelecionado = chave),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: empilharTemas ? 12 : 8,
                                      vertical: empilharTemas ? 10 : 8,
                                    ),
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
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                t['nome'].toString(),
                                                maxLines: empilharTemas ? 2 : 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: empilharTemas ? 13 : 12,
                                                ),
                                              ),
                                              Text(
                                                t['sub'].toString(),
                                                maxLines: empilharTemas ? 2 : 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: empilharTemas ? 11 : 10,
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
                              }).toList();

                              if (empilharTemas) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: cardsTemas
                                      .map((card) => Padding(
                                            padding: const EdgeInsets.only(bottom: 8),
                                            child: card,
                                          ))
                                      .toList(),
                                );
                              }

                              return GridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 2,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 2.5,
                                children: cardsTemas,
                              );
                            },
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
                          const SizedBox(height: 16),

                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF1B5E20),
                                side: const BorderSide(color: Color(0xFF1B5E20), width: 1.5),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: _abrirGeradorArtePng,
                              icon: const Icon(Icons.image_outlined),
                              label: const Text(
                                'Gerar Arte PNG (WhatsApp / Insta)',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),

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

class _DialogGeradorArtePng extends StatefulWidget {
  final String baseUrl;
  final String titulo;
  final String validade;
  final String badge;
  final Color corPrimaria;
  final Color corDestaque;
  final List<dynamic> produtosCandidatos;
  final int totalOfertasEdicao;
  final void Function(String msg, {bool erro}) onAviso;

  const _DialogGeradorArtePng({
    required this.baseUrl,
    required this.titulo,
    required this.validade,
    required this.badge,
    required this.corPrimaria,
    required this.corDestaque,
    required this.produtosCandidatos,
    required this.totalOfertasEdicao,
    required this.onAviso,
  });

  @override
  State<_DialogGeradorArtePng> createState() => _DialogGeradorArtePngState();
}

class _DialogGeradorArtePngState extends State<_DialogGeradorArtePng> {
  final GlobalKey _posterKey = GlobalKey();
  bool _formatoVertical = false; // false = 1:1 (1080x1080), true = 9:16 (1080x1920)
  int _qtdProdutosExibir = 4;
  bool _carregandoImagens = true;
  bool _exportando = false;

  final Map<int, Uint8List> _imagensBytes = {};
  late final TextEditingController _rodapeUrlCtrl;

  @override
  void initState() {
    super.initState();
    _qtdProdutosExibir = widget.produtosCandidatos.length >= 4
        ? 4
        : widget.produtosCandidatos.length;
    _rodapeUrlCtrl = TextEditingController(text: 'tescarollo.vercel.app/?encarte=1');
    _preCarregarImagens();
  }

  @override
  void dispose() {
    _rodapeUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _preCarregarImagens() async {
    setState(() => _carregandoImagens = true);
    for (final p in widget.produtosCandidatos) {
      final id = int.tryParse((p['id'] ?? '').toString());
      final url = (p['imagem_url'] ?? '').toString().trim();
      if (id == null || !url.startsWith('http')) continue;

      Uint8List? bytes = await _baixarBytesImagem(url);
      if (bytes != null && bytes.isNotEmpty) {
        _imagensBytes[id] = bytes;
      }
    }
    if (mounted) {
      setState(() => _carregandoImagens = false);
    }
  }

  Future<Uint8List?> _baixarBytesImagem(String url) async {
    try {
      final respDireta = await http.get(Uri.parse(url));
      if (respDireta.statusCode == 200 && respDireta.bodyBytes.isNotEmpty) {
        return respDireta.bodyBytes;
      }
    } catch (_) {
      // Fallback pelo proxy do backend quando CORS bloquear leitura direta no navegador
    }
    try {
      final proxyUrl =
          '${widget.baseUrl}/api/proxy-imagem?url=${Uri.encodeComponent(url)}';
      final respProxy = await http.get(Uri.parse(proxyUrl));
      if (respProxy.statusCode == 200 && respProxy.bodyBytes.isNotEmpty) {
        return respProxy.bodyBytes;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _exportarPng() async {
    setState(() => _exportando = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final boundary =
          _posterKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        widget.onAviso('Não foi possível capturar a arte. Tente novamente.', erro: true);
        return;
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        widget.onAviso('Falha ao codificar PNG.', erro: true);
        return;
      }

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final sufixo = _formatoVertical ? 'stories_vertical' : 'whatsapp_quadrado';
      final nomeArquivo = 'jornal_tescarollo_$sufixo.png';
      final resultado = await salvarPngEncarte(pngBytes, nomeArquivo);

      widget.onAviso(resultado);
    } catch (e) {
      widget.onAviso('Erro ao exportar imagem PNG: $e', erro: true);
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxDisponivel = widget.produtosCandidatos.length;
    final qtdEfetiva = _qtdProdutosExibir.clamp(1, maxDisponivel);
    final itensArte = widget.produtosCandidatos.take(qtdEfetiva).toList();

    const double larguraLogica = 540.0;
    final double alturaLogica = _formatoVertical ? 960.0 : 540.0;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980, maxHeight: 760),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome, color: widget.corPrimaria),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Estúdio de Arte PNG — Pronto para WhatsApp e Instagram',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Coluna esquerda: Prévia escalada do cartaz
                    Expanded(
                      flex: 6,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: _carregandoImagens
                              ? const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(),
                                    SizedBox(height: 12),
                                    Text('Preparando fotos em alta definição...'),
                                  ],
                                )
                              : FittedBox(
                                  fit: BoxFit.contain,
                                  child: RepaintBoundary(
                                    key: _posterKey,
                                    child: SizedBox(
                                      width: larguraLogica,
                                      height: alturaLogica,
                                      child: _construirCartazTabloide(
                                        itens: itensArte,
                                        vertical: _formatoVertical,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),

                    // Coluna direita: Controles de formato e download
                    Expanded(
                      flex: 4,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Formato da Imagem',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            const SizedBox(height: 8),
                            SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment<bool>(
                                  value: false,
                                  icon: Icon(Icons.crop_square),
                                  label: Text('1:1 WhatsApp'),
                                ),
                                ButtonSegment<bool>(
                                  value: true,
                                  icon: Icon(Icons.stay_current_portrait),
                                  label: Text('9:16 Stories'),
                                ),
                              ],
                              selected: {_formatoVertical},
                              onSelectionChanged: (s) {
                                setState(() {
                                  _formatoVertical = s.first;
                                  if (_formatoVertical && maxDisponivel >= 6) {
                                    _qtdProdutosExibir = 6;
                                  } else if (!_formatoVertical && _qtdProdutosExibir > 4) {
                                    _qtdProdutosExibir = 4;
                                  }
                                });
                              },
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _formatoVertical
                                  ? 'Resolução: 1080 × 1920 px (Status WhatsApp e Instagram Stories)'
                                  : 'Resolução: 1080 × 1080 px (Grupos de WhatsApp e Feed Instagram)',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 18),

                            const Text(
                              'Quantidade de Ofertas na Arte',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [2, 4, 6]
                                  .where((n) => n <= maxDisponivel)
                                  .map((n) => ChoiceChip(
                                        label: Text('$n ofertas'),
                                        selected: qtdEfetiva == n,
                                        onSelected: (_) =>
                                            setState(() => _qtdProdutosExibir = n),
                                      ))
                                  .toList(),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Dica: marque produtos com a estrela ⭐ na lista para escolher quais aparecem primeiro na arte.',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 18),

                            TextField(
                              controller: _rodapeUrlCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Link / Chamada no Rodapé',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 22),

                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B5E20),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: (_carregandoImagens || _exportando)
                                    ? null
                                    : _exportarPng,
                                icon: const Icon(Icons.download),
                                label: Text(
                                  _exportando
                                      ? 'Gerando PNG...'
                                      : 'Baixar Imagem PNG',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirCartazTabloide({
    required List<dynamic> itens,
    required bool vertical,
  }) {
    final corTextoDestaque = widget.corDestaque.computeLuminance() > 0.5
        ? Colors.black87
        : Colors.white;

    final int colunas = itens.length <= 1 ? 1 : 2;
    final int linhas = (itens.length / colunas).ceil().clamp(1, 3);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border.all(color: widget.corPrimaria, width: 6),
      ),
      child: Column(
        children: [
          // Cabeçalho do Tabloide
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: 20,
              vertical: vertical ? 24 : 14,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  widget.corPrimaria,
                  Color.lerp(widget.corPrimaria, Colors.black, 0.25) ??
                      widget.corPrimaria,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: widget.corDestaque,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.badge.toUpperCase(),
                        style: TextStyle(
                          fontSize: vertical ? 11 : 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                          color: corTextoDestaque,
                        ),
                      ),
                    ),
                    const Text(
                      'SUPERMERCADO TESCAROLLO',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: vertical ? 12 : 6),
                Text(
                  widget.titulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: vertical ? 28 : 21,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                if (widget.validade.isNotEmpty) ...[
                  SizedBox(height: vertical ? 8 : 4),
                  Row(
                    children: [
                      Icon(Icons.calendar_today,
                          size: 12, color: widget.corDestaque),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.validade,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Grade de Produtos
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(vertical ? 16 : 10),
              child: Column(
                children: List.generate(linhas, (r) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: r < linhas - 1 ? 10 : 0),
                      child: Row(
                        children: List.generate(colunas, (c) {
                          final idx = r * colunas + c;
                          if (idx >= itens.length) {
                            return const Expanded(child: SizedBox());
                          }
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                  right: c < colunas - 1 ? 10 : 0),
                              child: _construirCardProdutoArte(
                                itens[idx],
                                vertical: vertical,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),

          // Rodapé com CTA para o site
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: 18,
              vertical: vertical ? 16 : 10,
            ),
            color: widget.corPrimaria,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Veja todas as ${widget.totalOfertasEdicao} ofertas e peça online:',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _rodapeUrlCtrl.text.trim().isEmpty
                            ? 'tescarollo.vercel.app/?encarte=1'
                            : _rodapeUrlCtrl.text.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.corDestaque,
                          fontSize: vertical ? 15 : 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: widget.corDestaque,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'CLUBE\nBOX PRIME',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: corTextoDestaque,
                      fontWeight: FontWeight.w900,
                      fontSize: 9,
                      height: 1.1,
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

  Widget _construirCardProdutoArte(dynamic prod, {required bool vertical}) {
    final id = int.tryParse((prod['id'] ?? '').toString()) ?? 0;
    final bytes = _imagensBytes[id];
    final preco = double.tryParse((prod['preco'] ?? 0).toString()) ?? 0;
    final clube = double.tryParse((prod['preco_clube'] ?? 0).toString()) ?? 0;
    final temClube = clube > 0 && clube < preco;
    final precoFinal = temClube ? clube : preco;
    final descontoPct = temClube && preco > 0
        ? (((preco - clube) / preco) * 100).round()
        : 0;
    final unidade = (prod['unidade'] ?? 'un').toString();

    return Container(
      padding: EdgeInsets.all(vertical ? 10 : 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.corPrimaria.withValues(alpha: 0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Imagem + Selos
          Expanded(
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: bytes != null
                        ? Image.memory(bytes, fit: BoxFit.contain)
                        : Icon(Icons.shopping_bag_outlined,
                            size: 42, color: Colors.grey.shade400),
                  ),
                ),
                if (descontoPct > 0)
                  Positioned(
                    top: 0,
                    left: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDC2626),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '-$descontoPct%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),

          // Nome do Produto
          Text(
            (prod['nome'] ?? '').toString(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: vertical ? 12 : 10.5,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF1E293B),
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),

          // Etiqueta de Preço
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: widget.corPrimaria,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                if (temClube)
                  Text(
                    'De R\$ ${preco.toStringAsFixed(2).replaceAll('.', ',')}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 9,
                      decoration: TextDecoration.lineThrough,
                      decorationColor: Colors.white70,
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      'R\$ ${precoFinal.toStringAsFixed(2).replaceAll('.', ',')}',
                      style: TextStyle(
                        color: widget.corDestaque,
                        fontSize: vertical ? 17 : 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '/$unidade',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}