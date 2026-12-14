import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

typedef ProdMap = Map<String, dynamic>;

class _TemaEncarteMobile {
  final String nome;
  final Color primaria;
  final Color secundaria;
  final Color badgeBg;
  final Color badgeText;
  final Color pageBg;
  final Color priceBg;
  final Color priceText;

  const _TemaEncarteMobile({
    required this.nome,
    required this.primaria,
    required this.secundaria,
    required this.badgeBg,
    required this.badgeText,
    required this.pageBg,
    required this.priceBg,
    required this.priceText,
  });
}

const Map<String, _TemaEncarteMobile> _temasEncarte = {
  'classico_tescarollo': _TemaEncarteMobile(
    nome: 'Clássico Tescarollo',
    primaria: Color(0xFF1B5E20),
    secundaria: Color(0xFF2E7D32),
    badgeBg: Color(0xFFF59E0B),
    badgeText: Color(0xFF1B5E20),
    pageBg: Color(0xFFF4F7F4),
    priceBg: Color(0xFF2E7D32),
    priceText: Colors.white,
  ),
  'quinta_verde': _TemaEncarteMobile(
    nome: 'Quinta Verde / Hortifruti',
    primaria: Color(0xFF14532D),
    secundaria: Color(0xFF15803D),
    badgeBg: Color(0xFFBEF264),
    badgeText: Color(0xFF14532D),
    pageBg: Color(0xFFF7FEE7),
    priceBg: Color(0xFF15803D),
    priceText: Colors.white,
  ),
  'churrasco_brasa': _TemaEncarteMobile(
    nome: 'Especial Churrasco & Bebidas',
    primaria: Color(0xFF18181B),
    secundaria: Color(0xFF7F1D1D),
    badgeBg: Color(0xFFDC2626),
    badgeText: Colors.white,
    pageBg: Color(0xFFF5F5F4),
    priceBg: Color(0xFFDC2626),
    priceText: Colors.white,
  ),
  'super_tabloide': _TemaEncarteMobile(
    nome: 'Super Tabloide Fim de Semana',
    primaria: Color(0xFF991B1B),
    secundaria: Color(0xFFDC2626),
    badgeBg: Color(0xFFFACC15),
    badgeText: Color(0xFF450A0A),
    pageBg: Color(0xFFFFFBEB),
    priceBg: Color(0xFFB91C1C),
    priceText: Color(0xFFFACC15),
  ),
};

String _normalizarTexto(String texto) {
  const comAcento = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const semAcento = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  var resultado = texto;
  for (int i = 0; i < comAcento.length; i++) {
    resultado = resultado.replaceAll(comAcento[i], semAcento[i]);
  }
  return resultado.toLowerCase().trim();
}

String _formatarMoedaBr(double valor) {
  final fixo = valor.toStringAsFixed(2).replaceAll('.', ',');
  return 'R\$ $fixo';
}

double _toDouble(dynamic v) {
  if (v == null) return 0.0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '.')) ?? 0.0;
}

int _toInt(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  return int.tryParse(v.toString()) ?? 0;
}

class _InfoPreco {
  final double normal;
  final double clube;
  final bool temClube;
  final double destaque;
  final int descontoPct;

  const _InfoPreco({
    required this.normal,
    required this.clube,
    required this.temClube,
    required this.destaque,
    required this.descontoPct,
  });

  factory _InfoPreco.fromProduto(ProdMap p) {
    final normal = _toDouble(p['preco']);
    final clube = _toDouble(p['preco_clube']);
    final temClube = clube > 0 && clube < normal;
    final destaque = temClube ? clube : normal;
    final pct = (temClube && normal > 0)
        ? (((normal - clube) / normal) * 100).round()
        : 0;
    return _InfoPreco(
      normal: normal,
      clube: clube,
      temClube: temClube,
      destaque: destaque,
      descontoPct: pct,
    );
  }
}

class JornalOfertasHomeCard extends StatelessWidget {
  final ProdMap encarte;
  final VoidCallback onAbrirJornal;

  const JornalOfertasHomeCard({
    super.key,
    required this.encarte,
    required this.onAbrirJornal,
  });

  @override
  Widget build(BuildContext context) {
    final rawProdutos = (encarte['produtos'] as List<dynamic>? ?? [])
        .whereType()
        .map((e) => ProdMap.from(e))
        .where((p) => (p['imagem_url'] ?? '').toString().trim().isNotEmpty)
        .toList();

    if (rawProdutos.isEmpty) return const SizedBox.shrink();

    final config = (encarte['config_encarte'] is Map)
        ? ProdMap.from(encarte['config_encarte'] as Map)
        : <String, dynamic>{};
    final temaChave = (config['tema_arte'] ?? 'classico_tescarollo').toString();
    final tema =
        _temasEncarte[temaChave] ?? _temasEncarte['classico_tescarollo']!;

    final titulo = (encarte['titulo'] ?? 'Jornal de Ofertas').toString();
    final validade = (config['validade_texto'] ??
            encarte['subtitulo'] ??
            'Ofertas válidas enquanto durarem os estoques')
        .toString();
    final badge =
        (encarte['badge_texto'] ?? 'Jornal de Ofertas Digital').toString();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: InkWell(
        onTap: onAbrirJornal,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [tema.primaria, tema.secundaria],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: tema.primaria.withValues(alpha: 0.28),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: tema.badgeBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.newspaper_rounded,
                            size: 14, color: tema.badgeText),
                        const SizedBox(width: 5),
                        Text(
                          badge.toUpperCase(),
                          style: TextStyle(
                            color: tema.badgeText,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${rawProdutos.length} ofertas',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                titulo,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                validade,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.88),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount:
                            rawProdutos.length > 3 ? 3 : rawProdutos.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, idx) {
                          final prod = rawProdutos[idx];
                          return Container(
                            width: 52,
                            height: 52,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Image.network(
                              prod['imagem_url'].toString(),
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.local_offer_outlined,
                                size: 20,
                                color: Colors.grey,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: onAbrirJornal,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tema.badgeBg,
                      foregroundColor: tema.badgeText,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: const Text(
                      'Folhear Jornal',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class JornalOfertasScreen extends StatefulWidget {
  final ProdMap encarte;
  final Map<int, int> carrinho;
  final VoidCallback? onCarrinhoAtualizado;
  final void Function(ProdMap produto)? onAbrirDetalhe;
  final VoidCallback? onIrParaSacola;

  const JornalOfertasScreen({
    super.key,
    required this.encarte,
    required this.carrinho,
    this.onCarrinhoAtualizado,
    this.onAbrirDetalhe,
    this.onIrParaSacola,
  });

  @override
  State<JornalOfertasScreen> createState() => _JornalOfertasScreenState();
}

class _JornalOfertasScreenState extends State<JornalOfertasScreen> {
  final TextEditingController _buscaCtrl = TextEditingController();
  String _departamentoSelecionado = 'todos';
  String _ordenacao = 'destaque';

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  ProdMap get _config {
    final cfg = widget.encarte['config_encarte'];
    if (cfg is Map) return ProdMap.from(cfg);
    return {};
  }

  _TemaEncarteMobile get _tema {
    final chave = (_config['tema_arte'] ?? 'classico_tescarollo').toString();
    return _temasEncarte[chave] ?? _temasEncarte['classico_tescarollo']!;
  }

  List<ProdMap> get _todosProdutos {
    final lista = widget.encarte['produtos'];
    if (lista is! List) return [];
    return lista
        .whereType()
        .map((e) => ProdMap.from(e))
        .where((p) => (p['imagem_url'] ?? '').toString().trim().isNotEmpty)
        .toList();
  }

  Set<int> get _capaIds {
    final raw = _config['capa_produto_ids'];
    if (raw is! List) return {};
    return raw.map((e) => _toInt(e)).where((id) => id > 0).toSet();
  }

  String _obterDepartamento(ProdMap p) {
    return (p['categoria'] ?? p['categoria_nome'] ?? '').toString().trim();
  }

  List<String> get _departamentosPresentes {
    final vistos = <String>{};
    final lista = <String>[];
    for (final p in _todosProdutos) {
      final dep = _obterDepartamento(p);
      if (dep.isNotEmpty && vistos.add(dep)) {
        lista.add(dep);
      }
    }
    return lista;
  }

  bool get _modoExploracaoAtivo {
    return _departamentoSelecionado != 'todos' ||
        _buscaCtrl.text.trim().isNotEmpty ||
        _ordenacao != 'destaque';
  }

  List<ProdMap> get _produtosFiltrados {
    var lista = List<ProdMap>.from(_todosProdutos);

    if (_departamentoSelecionado != 'todos') {
      lista = lista
          .where((p) => _obterDepartamento(p) == _departamentoSelecionado)
          .toList();
    }

    final termo = _normalizarTexto(_buscaCtrl.text);
    if (termo.isNotEmpty) {
      lista = lista.where((p) {
        final nome = _normalizarTexto((p['nome'] ?? '').toString());
        final dep = _normalizarTexto(_obterDepartamento(p));
        return nome.contains(termo) || dep.contains(termo);
      }).toList();
    }

    if (_ordenacao == 'maior_desconto') {
      lista.sort((a, b) {
        final pa = _InfoPreco.fromProduto(a);
        final pb = _InfoPreco.fromProduto(b);
        if (pb.descontoPct != pa.descontoPct) {
          return pb.descontoPct.compareTo(pa.descontoPct);
        }
        return pa.destaque.compareTo(pb.destaque);
      });
    } else if (_ordenacao == 'menor_preco') {
      lista.sort((a, b) {
        final pa = _InfoPreco.fromProduto(a);
        final pb = _InfoPreco.fromProduto(b);
        return pa.destaque.compareTo(pb.destaque);
      });
    }

    return lista;
  }

  List<ProdMap> get _itensCapa {
    if (_modoExploracaoAtivo) return [];
    final filtrados = _produtosFiltrados;
    final marcados =
        filtrados.where((p) => _capaIds.contains(_toInt(p['id']))).toList();
    if (marcados.isNotEmpty) return marcados.take(4).toList();
    return filtrados.take(filtrados.length >= 2 ? 2 : filtrados.length).toList();
  }

  List<ProdMap> get _itensMiolo {
    final capa = _itensCapa;
    if (capa.isEmpty) return _produtosFiltrados;
    final idsCapa = capa.map((p) => _toInt(p['id'])).toSet();
    return _produtosFiltrados
        .where((p) => !idsCapa.contains(_toInt(p['id'])))
        .toList();
  }

  int get _totalItensSacola {
    int soma = 0;
    for (final qtd in widget.carrinho.values) {
      if (qtd > 0) soma += qtd;
    }
    return soma;
  }

  void _alterarQuantidade(int produtoId, int novaQtd) {
    setState(() {
      if (novaQtd <= 0) {
        widget.carrinho.remove(produtoId);
      } else {
        widget.carrinho[produtoId] = novaQtd;
      }
    });
    widget.onCarrinhoAtualizado?.call();
  }

  void _limparFiltros() {
    setState(() {
      _departamentoSelecionado = 'todos';
      _buscaCtrl.clear();
      _ordenacao = 'destaque';
    });
  }

  Future<void> _compartilharJornal() async {
    final titulo =
        (widget.encarte['titulo'] ?? 'Jornal de Ofertas').toString();
    final validade =
        (_config['validade_texto'] ?? widget.encarte['subtitulo'] ?? '')
            .toString();
    final destaques = (_itensCapa.isNotEmpty ? _itensCapa : _todosProdutos)
        .take(3)
        .map((p) {
          final info = _InfoPreco.fromProduto(p);
          return '• ${p['nome']}: ${_formatarMoedaBr(info.destaque)}';
        })
        .join('\n');

    final texto = [
      '📰 *$titulo* — Supermercado Tescarollo',
      if (validade.isNotEmpty) '📅 _${validade}_',
      '',
      if (destaques.isNotEmpty) '🔥 *Destaques da edição:*\n$destaques\n',
      '🛒 Confira todas as ofertas:',
      'https://tescarollo.vercel.app/?encarte=1',
    ].join('\n');

    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Resumo e link do Jornal copiados! Cole no WhatsApp para compartilhar.',
        ),
        backgroundColor: _tema.primaria,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = _tema;
    final titulo =
        (widget.encarte['titulo'] ?? 'Jornal de Ofertas Tescarollo').toString();
    final validade = (_config['validade_texto'] ??
            widget.encarte['subtitulo'] ??
            'Ofertas válidas enquanto durarem os estoques')
        .toString();
    final badge =
        (widget.encarte['badge_texto'] ?? 'Jornal de Ofertas Digital')
            .toString();
    final bannerTopo = (widget.encarte['banner_topo_url'] ??
            widget.encarte['banner_url'] ??
            '')
        .toString()
        .trim();

    final filtrados = _produtosFiltrados;
    final capa = _itensCapa;
    final miolo = _itensMiolo;
    final departamentos = _departamentosPresentes;

    return Scaffold(
      backgroundColor: tema.pageBg,
      appBar: AppBar(
        backgroundColor: tema.primaria,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              validade,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 11,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _compartilharJornal,
            tooltip: 'Compartilhar Jornal',
            icon: const Icon(Icons.share_rounded, color: Colors.white),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                TextField(
                  controller: _buscaCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText:
                        'Buscar oferta no jornal (ex: arroz, carne, café)...',
                    hintStyle:
                        TextStyle(fontSize: 13, color: Colors.grey.shade500),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _buscaCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => setState(() => _buscaCtrl.clear()),
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _buildSortChip(
                        label: 'Maior Desconto %',
                        icon: Icons.percent_rounded,
                        ativo: _ordenacao == 'maior_desconto',
                        onTap: () => setState(() {
                          _ordenacao = _ordenacao == 'maior_desconto'
                              ? 'destaque'
                              : 'maior_desconto';
                        }),
                      ),
                      const SizedBox(width: 6),
                      _buildSortChip(
                        label: 'Menor Preço',
                        icon: Icons.arrow_downward_rounded,
                        ativo: _ordenacao == 'menor_preco',
                        onTap: () => setState(() {
                          _ordenacao = _ordenacao == 'menor_preco'
                              ? 'destaque'
                              : 'menor_preco';
                        }),
                      ),
                      if (departamentos.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 1,
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(width: 8),
                        _buildDeptChip(
                          label: 'Todas (${_todosProdutos.length})',
                          ativo: _departamentoSelecionado == 'todos',
                          onTap: () => setState(
                              () => _departamentoSelecionado = 'todos'),
                        ),
                        ...departamentos.map(
                          (dep) => Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: _buildDeptChip(
                              label: dep,
                              ativo: _departamentoSelecionado == dep,
                              onTap: () => setState(
                                  () => _departamentoSelecionado = dep),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                if (bannerTopo.startsWith('http'))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.network(
                        bannerTopo,
                        height: 145,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                if (_modoExploracaoAtivo && filtrados.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Exibindo ${filtrados.length} ${filtrados.length == 1 ? 'oferta' : 'ofertas'}'
                            '${_ordenacao == 'maior_desconto' ? ' • maior desconto' : ''}'
                            '${_ordenacao == 'menor_preco' ? ' • menor preço' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: _limparFiltros,
                          child: Text(
                            'Restaurar capa',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: tema.primaria,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (filtrados.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.search_off_rounded,
                            size: 44, color: Colors.grey.shade400),
                        const SizedBox(height: 10),
                        const Text(
                          'Nenhuma oferta encontrada no jornal com esse filtro.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _limparFiltros,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: tema.primaria,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Mostrar todas as ofertas'),
                        ),
                      ],
                    ),
                  ),
                if (capa.isNotEmpty) ...[
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: tema.badgeBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_awesome_rounded,
                                size: 14, color: tema.badgeText),
                            const SizedBox(width: 4),
                            Text(
                              'DESTAQUES DA CAPA • ${badge.toUpperCase()}',
                              style: TextStyle(
                                color: tema.badgeText,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...capa.map((prod) => _buildCardCapa(prod)),
                  const SizedBox(height: 8),
                ],
                if (miolo.isNotEmpty) ...[
                  if (capa.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10, top: 4),
                      child: Text(
                        'MAIS OFERTAS DESTA EDIÇÃO',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Colors.grey.shade700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: miolo.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.64,
                    ),
                    itemBuilder: (context, idx) => _buildCardGrid(miolo[idx]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _totalItensSacola > 0
                      ? '$_totalItensSacola ${_totalItensSacola == 1 ? 'item' : 'itens'} na sacola'
                      : 'Adicione itens direto do jornal',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade800,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  widget.onIrParaSacola?.call();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: tema.primaria,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(Icons.shopping_bag_rounded,
                    size: 18, color: tema.badgeBg),
                label: Text(
                  'Ver Sacola ($_totalItensSacola)',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSortChip({
    required String label,
    required IconData icon,
    required bool ativo,
    required VoidCallback onTap,
  }) {
    final tema = _tema;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: ativo ? tema.primaria : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: ativo ? tema.primaria : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14, color: ativo ? Colors.white : Colors.grey.shade700),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: ativo ? Colors.white : Colors.grey.shade800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeptChip({
    required String label,
    required bool ativo,
    required VoidCallback onTap,
  }) {
    final tema = _tema;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: ativo ? tema.primaria : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: ativo ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildCardCapa(ProdMap prod) {
    final tema = _tema;
    final id = _toInt(prod['id']);
    final qtd = widget.carrinho[id] ?? 0;
    final info = _InfoPreco.fromProduto(prod);
    final unidade = (prod['unidade'] ?? 'un').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: tema.primaria.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => widget.onAbrirDetalhe?.call(prod),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 105,
                  height: 105,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade100),
                  ),
                  child: Image.network(
                    prod['imagem_url'].toString(),
                    fit: BoxFit.contain,
                  ),
                ),
                if (info.descontoPct > 0)
                  Positioned(
                    top: -4,
                    left: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.red.shade600,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '-${info.descontoPct}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'SUPER OFERTA',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      color: Colors.amber.shade900,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                GestureDetector(
                  onTap: () => widget.onAbrirDetalhe?.call(prod),
                  child: Text(
                    (prod['nome'] ?? '').toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                if (info.temClube)
                  Text(
                    'De ${_formatarMoedaBr(info.normal)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade500,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: tema.priceBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _formatarMoedaBr(info.destaque),
                        style: TextStyle(
                          color: tema.priceText,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '/$unidade',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildControleQuantidade(id, qtd, compacto: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardGrid(ProdMap prod) {
    final tema = _tema;
    final id = _toInt(prod['id']);
    final qtd = widget.carrinho[id] ?? 0;
    final info = _InfoPreco.fromProduto(prod);
    final unidade = (prod['unidade'] ?? 'un').toString();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => widget.onAbrirDetalhe?.call(prod),
            child: Stack(
              children: [
                Container(
                  height: 105,
                  width: double.infinity,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Image.network(
                    prod['imagem_url'].toString(),
                    fit: BoxFit.contain,
                  ),
                ),
                if (info.descontoPct > 0)
                  Positioned(
                    top: 0,
                    left: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red.shade600,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '-${info.descontoPct}%',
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
          const SizedBox(height: 6),
          Expanded(
            child: GestureDetector(
              onTap: () => widget.onAbrirDetalhe?.call(prod),
              child: Text(
                (prod['nome'] ?? '').toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
          ),
          if (info.temClube)
            Text(
              _formatarMoedaBr(info.normal),
              style: TextStyle(
                fontSize: 10.5,
                color: Colors.grey.shade500,
                decoration: TextDecoration.lineThrough,
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: tema.priceBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _formatarMoedaBr(info.destaque),
                  style: TextStyle(
                    color: tema.priceText,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 3),
              Text(
                '/$unidade',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildControleQuantidade(id, qtd, compacto: true),
        ],
      ),
    );
  }

  Widget _buildControleQuantidade(int id, int qtd, {required bool compacto}) {
    final tema = _tema;
    if (qtd > 0) {
      return Container(
        height: compacto ? 32 : 36,
        decoration: BoxDecoration(
          color: tema.primaria.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: tema.primaria),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: Icon(Icons.remove_rounded, size: 17, color: tema.primaria),
              onPressed: () => _alterarQuantidade(id, qtd - 1),
            ),
            Text(
              '$qtd',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 13,
                color: tema.primaria,
              ),
            ),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: Icon(Icons.add_rounded, size: 17, color: tema.primaria),
              onPressed: () => _alterarQuantidade(id, qtd + 1),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: compacto ? double.infinity : null,
      height: compacto ? 32 : 36,
      child: ElevatedButton.icon(
        onPressed: () => _alterarQuantidade(id, 1),
        style: ElevatedButton.styleFrom(
          backgroundColor: tema.secundaria,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: const Icon(Icons.add_rounded, size: 16),
        label: Text(
          compacto ? 'Adicionar' : 'Adicionar à Sacola',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}