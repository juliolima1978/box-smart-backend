import 'dart:async';
import 'dart:convert';
import 'impressao_html_stub.dart'
    if (dart.library.html) 'impressao_html_web.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:audioplayers/audioplayers.dart';

import 'login_admin_screen.dart';
import 'zoom_imagem_produto.dart';

class FilaPedidosSeparadorScreen extends StatefulWidget {
  final String baseUrl;
  final String token;
  final String nomeSeparador;
  final bool dentroDoPortal;

  const FilaPedidosSeparadorScreen({
    super.key,
    required this.baseUrl,
    required this.token,
    required this.nomeSeparador,
    this.dentroDoPortal = false,
  });

  @override
  State<FilaPedidosSeparadorScreen> createState() =>
      _FilaPedidosSeparadorScreenState();
}

class _FilaPedidosSeparadorScreenState extends State<FilaPedidosSeparadorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Timer? _timerAutoRefresh;
  final AudioPlayer _audioPlayer = AudioPlayer();

  List<dynamic> _pedidosPendentes = [];
  List<dynamic> _pedidosEmSeparacao = [];
  List<dynamic> _pedidosConcluidos = [];

  bool _carregando = true;
  int _quantidadeAnteriorPendentes = 0;
  final Set<int> _idsPendentesConhecidos = {};
  bool _primeiraCargaConcluida = false;

  String _termoBusca = '';
  final TextEditingController _buscaController = TextEditingController();

  final Map<int, Map<int, bool>> _checklistItens = {};
  final Map<int, Map<int, bool>> _itensFaltantes = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _carregarPedidos();

    _timerAutoRefresh = Timer.periodic(const Duration(seconds: 10), (timer) {
      _carregarPedidos(silencioso: true);
    });
  }

  @override
  void dispose() {
    _timerAutoRefresh?.cancel();
    _tabController.dispose();
    _audioPlayer.dispose();
    _buscaController.dispose();
    super.dispose();
  }

  // ==========================================
  // ⚖️ FORMATAÇÃO INTELIGENTE DE QUANTIDADE E PESO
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
    if (nome.contains('pão francês') || nome.contains('pao frances')) {
      return 0.05;
    }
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

    final num? unidadesRaw =
    (item['unidades'] ??
        item['quantidade_unidades'] ??
        item['qtd_unidades'])
    as num?;
    final num? pesoMedioRaw =
    (item['peso_medio_unidade'] ??
        item['peso_unitario'] ??
        item['peso_unidade'])
    as num?;

    final double? pesoMedioEfetivo = pesoMedioRaw != null && pesoMedioRaw > 0
        ? pesoMedioRaw.toDouble()
        : _estimarPesoMedioPorNome((item['nome'] ?? '').toString());

    final num? pesoEstimadoRaw =
    (item['peso_estimado'] ?? item['peso_total']) as num?;

    final bool ehPesavel =
        unidade == 'kg' ||
            unidade == 'g' ||
            unidade == 'gr' ||
            item['pesavel'] == true ||
            item['venda_por_peso'] == true ||
            (quantidade % 1 != 0);

    // Caso 1: Backend envia unidades explícitas + peso
    if (unidadesRaw != null && unidadesRaw > 0) {
      final int un = unidadesRaw.toInt();
      final double pesoKg = pesoEstimadoRaw?.toDouble() ?? quantidade;
      final String pesoStr = _formatarNumeroLimpo(pesoKg);
      return {'textoPrincipal': '$un un (~$pesoStr kg)', 'ehPesavel': true};
    }

    // Caso 2: Produto pesável onde quantidade representa o peso total e existe peso médio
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

    // Caso 3: Produto pesável fracionado ou em kg sem contagem de unidades
    if (ehPesavel) {
      final String sufixo = (unidade == 'g' || unidade == 'gr') ? 'g' : 'kg';
      final String pesoStr = _formatarNumeroLimpo(quantidade);
      return {'textoPrincipal': '$pesoStr $sufixo', 'ehPesavel': true};
    }

    // Caso 4: Produto unitário comum
    final String qtdStr = _formatarNumeroLimpo(quantidade);
    return {'textoPrincipal': '$qtdStr un', 'ehPesavel': false};
  }

  // ==========================================
  // 🔄 CARREGAR PEDIDOS E ALERTA SONORO
  // ==========================================
  Future<void> _carregarPedidos({bool silencioso = false}) async {
    if (!silencioso) setState(() => _carregando = true);

    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/admin/pedidos'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> todos = json.decode(response.body);

        final pendentes = todos
            .where((p) => p['status'] == 'PENDENTE')
            .toList();
        final emSeparacao = todos
            .where((p) => p['status'] == 'EM_SEPARACAO')
            .toList();
        final concluidos = todos
            .where(
              (p) => [
            'SEPARADO',
            'SAIU_PARA_ENTREGA',
            'ENTREGUE',
            'CONCLUIDO',
            'CANCELADO',
          ].contains(p['status']),
        )
            .toList();

        final idsAtuais = pendentes
            .map((p) => (p['id'] as num?)?.toInt())
            .whereType<int>()
            .toSet();

        final List<int> novosIds = _primeiraCargaConcluida
            ? idsAtuais
                .where((id) => !_idsPendentesConhecidos.contains(id))
                .toList()
            : [];

        if (novosIds.isNotEmpty) {
          novosIds.sort();
          _tocarAlertaSonoro();
          _exibirSnackBarAlertaNovoPedido(novosIds);
        }

        _idsPendentesConhecidos.addAll(idsAtuais);
        _primeiraCargaConcluida = true;
        _quantidadeAnteriorPendentes = pendentes.length;

        if (mounted) {
          setState(() {
            _pedidosPendentes = pendentes;
            _pedidosEmSeparacao = emSeparacao;
            _pedidosConcluidos = concluidos;
            _carregando = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao carregar pedidos para separação: $e');
      if (mounted && !silencioso) setState(() => _carregando = false);
    }
  }

  Future<void> _tocarAlertaSonoro() async {
    try {
      await _audioPlayer.stop();
      await _audioPlayer.setReleaseMode(ReleaseMode.stop);
      await _audioPlayer.play(
        UrlSource(
          'https://assets.mixkit.co/active_storage/sfx/2869/2869-preview.mp3',
        ),
      );
    } catch (e) {
      debugPrint('Erro ao tocar som de alerta: $e');
    }
  }

  void _exibirSnackBarAlertaNovoPedido(List<int> novosIds) {
    if (!mounted) return;
    final resumoIds = novosIds.map((id) => '#$id').join(', ');
    final mensagem = novosIds.length == 1
        ? 'Novo pedido $resumoIds aguardando separação!'
        : '${novosIds.length} novos pedidos ($resumoIds) aguardando separação!';

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.notifications_active_rounded, color: Colors.amber),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensagem,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'OK',
          textColor: Colors.amber,
          onPressed: () {
            if (mounted) {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            }
          },
        ),
        backgroundColor: const Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 12),
      ),
    );
  }

  // ==========================================
  // 💬 WHATSAPP CLIENTE
  // ==========================================
  Future<void> _abrirWhatsAppCliente(
      Map<String, dynamic> pedido, {
        String? itemFaltanteNome,
      }) async {
    final cliente = pedido['cliente'] ?? {};
    final telefone = (cliente['telefone'] ?? pedido['cliente_telefone'] ?? '')
        .toString();
    final nomeCliente = pedido['cliente_nome'] ?? 'Cliente';
    final int pedidoId = pedido['id'];

    if (telefone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Telefone do cliente não cadastrado.'),
          backgroundColor: Color(0xFFD97706),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final numLimpo = telefone.replaceAll(RegExp(r'\D'), '');
    final numFormatado = numLimpo.startsWith('55') ? numLimpo : '55$numLimpo';

    final String textoMensagem = itemFaltanteNome != null
        ? 'Olá, $nomeCliente! Sou ${widget.nomeSeparador}, separador do Box Smart. No momento estou separando seu Pedido #$pedidoId e notei que o item "$itemFaltanteNome" está em falta no estoque. Gostaria de substituir por outro produto ou remover do pedido?'
        : 'Olá, $nomeCliente! Sou ${widget.nomeSeparador}, separador do Box Smart. Estou separando seu Pedido #$pedidoId e gostaria de falar com você.';

    final url = Uri.parse(
      'https://wa.me/$numFormatado?text=${Uri.encodeComponent(textoMensagem)}',
    );

    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Erro ao abrir o WhatsApp: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível abrir o WhatsApp.'),
            backgroundColor: Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ==========================================
  // 🖨️ IMPRIMIR COMANDA DE SEPARAÇÃO (WEB)
  // ==========================================
  String _escaparHtml(String texto) {
    return texto
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
  }

  void _imprimirComandaPedido(
      Map<String, dynamic> pedido,
      Map<String, List<dynamic>> itensPorCategoria,
      ) {
    final int pedidoId = pedido['id'] ?? 0;
    final String clienteNome =
    _escaparHtml((pedido['cliente_nome'] ?? 'Cliente').toString());
    final cliente = pedido['cliente'] ?? {};
    final String telefone = _escaparHtml(
      (cliente['telefone'] ?? pedido['cliente_telefone'] ?? 'Não informado')
          .toString(),
    );
    final String endereco = _escaparHtml(
      (pedido['endereco_entrega'] ?? 'Endereço não informado').toString(),
    );
    final double total = (pedido['total'] as num?)?.toDouble() ?? 0.0;
    final String formaPagamento = _escaparHtml(
      (pedido['forma_pagamento'] ?? '').toString().toUpperCase(),
    );
    final double trocoPara = (pedido['troco_para'] as num?)?.toDouble() ?? 0.0;
    final bool ehDinheiro = formaPagamento.toLowerCase().contains('dinheiro');
    final double valorTroco = trocoPara > total ? (trocoPara - total) : 0.0;

    final String substituicao =
    (pedido['opcao_substituicao'] ?? 'reembolso').toString() == 'similar'
        ? 'Substituir por similar'
        : 'Reembolsar valor';
    final String cpfNota = pedido['deseja_cpf_nota'] == true ? 'SIM' : 'NÃO';

    final agora = DateTime.now();
    final String dataHora =
        '${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year} '
        '${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}';

    final StringBuffer itensHtml = StringBuffer();

    itensPorCategoria.forEach((categoria, listaItens) {
      itensHtml.writeln('''
        <div class="categoria">${_escaparHtml(categoria.toUpperCase())}</div>
      ''');

      for (var item in listaItens) {
        final itemMap = Map<String, dynamic>.from(item as Map);
        final String nomeItem =
        _escaparHtml((itemMap['nome'] ?? 'Produto').toString());
        final infoQtd = _descreverQuantidadeItem(itemMap);
        final String qtdTexto =
        _escaparHtml(infoQtd['textoPrincipal'].toString());

        final String obsRaw = (itemMap['observacao_corte'] ??
            itemMap['observacao'] ??
            itemMap['corte'] ??
            '')
            .toString()
            .trim();

        String obsFormatada = '';
        if (obsRaw.isNotEmpty) {
          final obsUpper = obsRaw.toUpperCase();
          obsFormatada = (obsUpper.startsWith('MATURAÇÃO:') ||
              obsUpper.startsWith('CORTE:'))
              ? obsUpper
              : 'CORTE: $obsUpper';
        }

        itensHtml.writeln('''
          <div class="item">
            <div class="item-linha">
              <span class="check">[ &nbsp; ]</span>
              <span class="qtd">$qtdTexto</span>
              <span class="nome">$nomeItem</span>
            </div>
            ${obsFormatada.isNotEmpty ? '<div class="obs">★ ${_escaparHtml(obsFormatada)}</div>' : ''}
          </div>
        ''');
      }
    });

    final String htmlConteudo = '''
<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="UTF-8">
  <title>Comanda Pedido #$pedidoId</title>
  <style>
    @page { margin: 8mm; }
    body {
      font-family: 'Courier New', Courier, monospace;
      color: #000;
      max-width: 80mm;
      margin: 0 auto;
      font-size: 12px;
      line-height: 1.35;
    }
    .topo { text-align: center; border-bottom: 1px dashed #000; padding-bottom: 6px; margin-bottom: 8px; }
    .topo h2 { margin: 0; font-size: 16px; }
    .topo p { margin: 2px 0; font-size: 11px; }
    .bloco { border-bottom: 1px dashed #000; padding-bottom: 6px; margin-bottom: 8px; }
    .bloco p { margin: 2px 0; }
    .destaque { font-weight: bold; }
    .categoria {
      background: #eee;
      font-weight: bold;
      padding: 3px 5px;
      margin-top: 8px;
      margin-bottom: 4px;
      border-top: 1px solid #000;
      border-bottom: 1px solid #000;
    }
    .item { padding: 4px 0; border-bottom: 1px dotted #999; }
    .item-linha { display: flex; align-items: flex-start; gap: 6px; }
    .check { font-weight: bold; white-space: nowrap; }
    .qtd { font-weight: bold; white-space: nowrap; }
    .nome { flex: 1; }
    .obs {
      margin-left: 26px;
      margin-top: 2px;
      font-weight: bold;
      font-size: 11px;
    }
    .rodape { margin-top: 10px; text-align: right; font-size: 14px; font-weight: bold; }
  </style>
</head>
<body>
  <div class="topo">
    <h2>BOX SMART • SEPARAÇÃO</h2>
    <p class="destaque" style="font-size: 15px;">PEDIDO #$pedidoId</p>
    <p>Impresso em: $dataHora</p>
    <p>Operador: ${_escaparHtml(widget.nomeSeparador)}</p>
  </div>

  <div class="bloco">
    <p><span class="destaque">Cliente:</span> $clienteNome</p>
    <p><span class="destaque">Tel:</span> $telefone</p>
    <p><span class="destaque">Entrega:</span> $endereco</p>
  </div>

  <div class="bloco">
    <p><span class="destaque">Se faltar item:</span> $substituicao</p>
    <p><span class="destaque">CPF na Nota:</span> $cpfNota</p>
    <p><span class="destaque">Pagamento:</span> $formaPagamento</p>
    ${(ehDinheiro && trocoPara > 0) ? '<p class="destaque">TROCO P/ R\$ ${trocoPara.toStringAsFixed(2).replaceAll('.', ',')} (Levar R\$ ${valorTroco.toStringAsFixed(2).replaceAll('.', ',')})</p>' : ''}
  </div>

  ${itensHtml.toString()}

  <div class="rodape">
    TOTAL ESTIMADO: R\$ ${total.toStringAsFixed(2).replaceAll('.', ',')}
  </div>

  <script>
    window.onload = function() {
      window.print();
      setTimeout(function() { window.close(); }, 500);
    };
  </script>
</body>
</html>
''';

    final abriu = abrirHtmlImpressao(htmlConteudo);
    if (!abriu && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impressão em janela HTML disponível apenas na versão Web.'),
        ),
      );
    }
  }

  // ==========================================
  // 🔄 ATUALIZAR STATUS DO PEDIDO
  // ==========================================
  Future<void> _atualizarStatusPedido(int pedidoId, String novoStatus) async {
    try {
      final response = await http.put(
        Uri.parse('${widget.baseUrl}/admin/pedidos/$pedidoId/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: json.encode({
          'status': novoStatus,
          'separado_por': widget.nomeSeparador,
        }),
      );

      if (response.statusCode == 200) {
        await _carregarPedidos();

        if (novoStatus == 'EM_SEPARACAO' && mounted) {
          setState(() {
            _tabController.index = 1;
          });
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                novoStatus == 'EM_SEPARACAO'
                    ? 'Pedido #$pedidoId movido para Em Separação!'
                    : 'Pedido #$pedidoId atualizado para $novoStatus!',
              ),
              backgroundColor: const Color(0xFF059669),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Erro ao atualizar status: $e');
    }
  }

  // ==========================================
  // 🔍 FILTRO DE BUSCA DE PEDIDOS
  // ==========================================
  List<dynamic> _aplicarFiltroBusca(List<dynamic> lista) {
    if (_termoBusca.trim().isEmpty) return lista;

    final termo = _termoBusca.trim().toLowerCase();

    return lista.where((pedido) {
      final idStr = (pedido['id'] ?? '').toString();
      final clienteNome = (pedido['cliente_nome'] ?? '')
          .toString()
          .toLowerCase();
      final separadoPor = (pedido['separado_por'] ?? '')
          .toString()
          .toLowerCase();
      final itens = (pedido['itens'] as List<dynamic>?) ?? [];

      final contemNoItem = itens.any(
            (i) => (i['nome'] ?? '').toString().toLowerCase().contains(termo),
      );

      return idStr.contains(termo) ||
          clienteNome.contains(termo) ||
          separadoPor.contains(termo) ||
          contemNoItem;
    }).toList();
  }

  Future<void> _confirmarLogout() async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Encerrar Sessão',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: Color(0xFF0F172A),
          ),
        ),
        content: const Text(
          'Deseja realmente sair do aplicativo?',
          style: TextStyle(color: Color(0xFF475569), fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancelar',
              style: TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Sair',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => LoginAdminScreen(baseUrl: widget.baseUrl),
        ),
            (route) => false,
      );
    }
  }

  // ==========================================
  // BUILD DA TELA
  // ==========================================
  @override
  Widget build(BuildContext context) {
    final pendentesFiltrados = _aplicarFiltroBusca(_pedidosPendentes);
    final emSeparacaoFiltrados = _aplicarFiltroBusca(_pedidosEmSeparacao);
    final concluidosFiltrados = _aplicarFiltroBusca(_pedidosConcluidos);
    final bool isMobileLayout = MediaQuery.sizeOf(context).width < 700;
    final bool ocultarAppBarDuplicada = widget.dentroDoPortal && isMobileLayout;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: ocultarAppBarDuplicada ? null : AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.inventory_2_rounded,
                color: Color(0xFF60A5FA),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Fila de Separação',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Operador: ${widget.nomeSeparador}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF94A3B8),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFFCBD5E1)),
            tooltip: 'Atualizar fila',
            onPressed: () => _carregarPedidos(),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Color(0xFFF87171)),
            tooltip: 'Sair da Conta',
            onPressed: _confirmarLogout,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // BARRA DE ABAS SEGMENTADAS + BUSCA
          Container(
            padding: EdgeInsets.fromLTRB(
              isMobileLayout ? 10 : 16,
              isMobileLayout ? 8 : 12,
              isMobileLayout ? 10 : 16,
              isMobileLayout ? 8 : 12,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 760;

                final tabsContainer = Container(
                  padding: EdgeInsets.all(isCompact ? 3 : 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: isCompact,
                    tabAlignment: isCompact
                        ? TabAlignment.start
                        : TabAlignment.fill,
                    labelPadding: isCompact
                        ? const EdgeInsets.symmetric(horizontal: 6)
                        : null,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    labelColor: const Color(0xFF0F172A),
                    unselectedLabelColor: const Color(0xFF64748B),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: isCompact ? 11.5 : 13,
                    ),
                    unselectedLabelStyle: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: isCompact ? 11.5 : 13,
                    ),
                    tabs: [
                      _buildTabItem(
                        'Pendentes',
                        pendentesFiltrados.length,
                        const Color(0xFFD97706),
                      ),
                      _buildTabItem(
                        'Em Separação',
                        emSeparacaoFiltrados.length,
                        const Color(0xFF2563EB),
                      ),
                      _buildTabItem(
                        'Concluídos',
                        concluidosFiltrados.length,
                        const Color(0xFF059669),
                      ),
                    ],
                  ),
                );

                final tabsWidget = ocultarAppBarDuplicada
                    ? Row(
                        children: [
                          Expanded(child: tabsContainer),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFFF1F5F9),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(
                                Icons.refresh_rounded,
                                size: 19,
                                color: Color(0xFF334155),
                              ),
                              tooltip: 'Atualizar fila',
                              onPressed: () => _carregarPedidos(),
                            ),
                          ),
                        ],
                      )
                    : tabsContainer;

                final searchWidget = SizedBox(
                  height: 42,
                  child: TextField(
                    controller: _buscaController,
                    onChanged: (val) => setState(() => _termoBusca = val),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Buscar #Pedido, Cliente ou Produto...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF94A3B8),
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF64748B),
                        size: 20,
                      ),
                      suffixIcon: _termoBusca.isNotEmpty
                          ? IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: () {
                          _buscaController.clear();
                          setState(() => _termoBusca = '');
                        },
                      )
                          : null,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: Color(0xFF2563EB),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      tabsWidget,
                      const SizedBox(height: 10),
                      searchWidget,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(flex: 5, child: tabsWidget),
                    const SizedBox(width: 16),
                    Expanded(flex: 4, child: searchWidget),
                  ],
                );
              },
            ),
          ),

          // CONTEÚDO DAS ABAS
          Expanded(
            child: _carregando
                ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
                : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildListaPedidos(
                      pendentesFiltrados,
                      podeIniciar: true,
                      podeFinalizar: false,
                    ),
                    _buildListaPedidos(
                      emSeparacaoFiltrados,
                      podeIniciar: false,
                      podeFinalizar: true,
                    ),
                    _buildListaPedidos(
                      concluidosFiltrados,
                      podeIniciar: false,
                      podeFinalizar: false,
                      ehConcluido: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem(String titulo, int count, Color badgeColor) {
    return Tab(
      height: 36,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(titulo),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // CONSTRUTOR DA LISTA DE CARDS
  // ==========================================
  Widget _buildListaPedidos(
      List<dynamic> lista, {
        required bool podeIniciar,
        required bool podeFinalizar,
        bool ehConcluido = false,
      }) {
    if (lista.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  size: 42,
                  color: Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _termoBusca.isNotEmpty
                    ? 'Nenhum pedido encontrado para "$_termoBusca".'
                    : 'Nenhum pedido nesta etapa no momento.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bool ehCompactoLista = MediaQuery.sizeOf(context).width < 700;
    return ListView.builder(
      padding: EdgeInsets.all(ehCompactoLista ? 8 : 16),
      itemCount: lista.length,
      itemBuilder: (context, index) {
        final pedido = lista[index];
        final int pedidoId = pedido['id'];
        final List<dynamic> itens = pedido['itens'] ?? [];
        final double total = (pedido['total'] as num?)?.toDouble() ?? 0.0;
        final String clienteNome = pedido['cliente_nome'] ?? 'Cliente';
        final String endereco =
            pedido['endereco_entrega'] ?? 'Endereço não informado';
        final String? separadoPor = pedido['separado_por'];

        _checklistItens.putIfAbsent(pedidoId, () => {});
        _itensFaltantes.putIfAbsent(pedidoId, () => {});

        final int itensConcluidos = _checklistItens[pedidoId]!.values
            .where((v) => v == true)
            .length;
        final int itensFaltantesQtd = _itensFaltantes[pedidoId]!.values
            .where((v) => v == true)
            .length;
        final double progressoChecklist = itens.isNotEmpty
            ? ((itensConcluidos + itensFaltantesQtd) / itens.length).clamp(
          0.0,
          1.0,
        )
            : 0.0;

        final Map<String, List<dynamic>> itensPorCategoria = {};
        for (var item in itens) {
          final String cat =
              item['categoria_nome'] ?? item['categoria'] ?? 'Geral / Outros';
          itensPorCategoria.putIfAbsent(cat, () => []).add(item);
        }

        final String formaPagamento = (pedido['forma_pagamento'] ?? '')
            .toString();
        final double trocoPara =
            (pedido['troco_para'] as num?)?.toDouble() ?? 0.0;
        final bool ehDinheiro = formaPagamento.toLowerCase().contains(
          'dinheiro',
        );
        final double valorTrocoDevolver = trocoPara > total
            ? (trocoPara - total)
            : 0.0;
        final bool temTrocoParaDinheiro = ehDinheiro && trocoPara > 0;

        final Color corStatus = ehConcluido
            ? const Color(0xFF059669)
            : podeFinalizar
            ? (itensFaltantesQtd > 0
            ? const Color(0xFFEA580C)
            : const Color(0xFF2563EB))
            : const Color(0xFFD97706);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: podeFinalizar && itensFaltantesQtd > 0
                  ? const Color(0xFFFDBA74)
                  : const Color(0xFFE2E8F0),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.025),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: ValueKey('pedido_$pedidoId'),
              initiallyExpanded: podeFinalizar,
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8.0,
                      runSpacing: 4.0,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '#$pedidoId',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: corStatus.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            pedido['status'],
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: corStatus,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${itens.length} ${itens.length == 1 ? 'item' : 'itens'}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                        if (itensFaltantesQtd > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFFECACA),
                              ),
                            ),
                            child: Text(
                              '$itensFaltantesQtd em falta',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFFDC2626),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    'R\$ ${total.toStringAsFixed(2).replaceAll('.', ',')}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 15,
                          color: Color(0xFF64748B),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            clienteNome,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: Color(0xFF1E293B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        InkWell(
                          onTap: () => _imprimirComandaPedido(
                            pedido,
                            itensPorCategoria,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.print_rounded,
                                  color: Color(0xFF334155),
                                  size: 13,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Imprimir',
                                  style: TextStyle(
                                    color: Color(0xFF334155),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => _abrirWhatsAppCliente(pedido),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFA7F3D0),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chat_rounded,
                                  color: Color(0xFF059669),
                                  size: 13,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'WhatsApp',
                                  style: TextStyle(
                                    color: Color(0xFF059669),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: Color(0xFF64748B),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            endereco,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (separadoPor != null &&
                        separadoPor.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.badge_outlined,
                            size: 15,
                            color: Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Separador: $separadoPor',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (podeFinalizar) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: progressoChecklist,
                                color: itensFaltantesQtd > 0
                                    ? const Color(0xFFEA580C)
                                    : const Color(0xFF059669),
                                backgroundColor: const Color(0xFFE2E8F0),
                                minHeight: 6,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${itensConcluidos + itensFaltantesQtd}/${itens.length} conferidos',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              children: [
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                Container(
                  color: const Color(0xFFF8FAFC),
                  padding: EdgeInsets.all(ehCompactoLista ? 10 : 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // INSTRUÇÕES DO CLIENTE E PAGAMENTO
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(
                          horizontal: ehCompactoLista ? 10 : 12,
                          vertical: ehCompactoLista ? 8 : 12,
                        ),
                        margin: EdgeInsets.only(bottom: ehCompactoLista ? 10 : 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Wrap(
                          spacing: ehCompactoLista ? 8 : 16,
                          runSpacing: ehCompactoLista ? 6 : 8,
                          children: [
                            _buildInfoPill(
                              Icons.swap_horiz_rounded,
                              'Falta: ${(pedido['opcao_substituicao'] ?? 'reembolso').toString() == 'similar' ? 'Substituir por similar' : 'Reembolsar'}',
                              const Color(0xFF1D4ED8),
                            ),
                            _buildInfoPill(
                              Icons.receipt_outlined,
                              'CPF na Nota: ${pedido['deseja_cpf_nota'] == true ? 'SIM' : 'NÃO'}',
                              const Color(0xFF334155),
                            ),
                            _buildInfoPill(
                              Icons.credit_card_rounded,
                              'Pagamento: ${formaPagamento.toUpperCase()}',
                              const Color(0xFF059669),
                            ),
                          ],
                        ),
                      ),

                      // ALERTA DE TROCO EM DINHEIRO
                      if (temTrocoParaDinheiro)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFCD34D)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.payments_rounded,
                                color: Color(0xFFD97706),
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Pagamento em Dinheiro: Cliente paga com R\$ ${trocoPara.toStringAsFixed(2).replaceAll('.', ',')} • Levar troco de R\$ ${valorTrocoDevolver.toStringAsFixed(2).replaceAll('.', ',')}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // LISTA DE ITENS POR CATEGORIA
                      ...itensPorCategoria.entries.map((entry) {
                        final String categoriaNome = entry.key;
                        final List<dynamic> itensCategoria = entry.value;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 6, bottom: 8),
                              child: Row(
                                children: [
                                  Container(
                                    width: 4,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2563EB),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    categoriaNome.toUpperCase(),
                                    style: const TextStyle(
                                      color: Color(0xFF334155),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 11,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...itensCategoria.map((item) {
                              final Map<String, dynamic> itemMap =
                              Map<String, dynamic>.from(item as Map);
                              final int itemId = itemMap['id'] ?? 0;
                              final String nomeItem =
                                  itemMap['nome'] ?? 'Produto';

                              // ⚖️ Descrição inteligente de peso/quantidade
                              final infoQtd = _descreverQuantidadeItem(itemMap);
                              final String textoQuantidade =
                              infoQtd['textoPrincipal'];
                              final bool ehPesavel =
                                  infoQtd['ehPesavel'] == true;

                              // 🥩 Corte do Açougue
                              final String observacaoCorte =
                              (itemMap['observacao_corte'] ??
                                  itemMap['observacao'] ??
                                  itemMap['corte'] ??
                                  '')
                                  .toString()
                                  .trim();

                              final double precoUnit =
                                  (itemMap['preco_unitario'] as num?)
                                      ?.toDouble() ??
                                      0.0;
                              final double quantidade =
                                  (itemMap['quantidade'] as num?)?.toDouble() ??
                                      1.0;
                              final double subtotalItem =
                                  precoUnit * quantidade;

                              final bool marcado =
                                  _checklistItens[pedidoId]?[itemId] ?? false;
                              final bool emFalta =
                                  _itensFaltantes[pedidoId]?[itemId] ?? false;

                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: emFalta
                                      ? const Color(0xFFFEF2F2)
                                      : (marcado && !ehConcluido)
                                      ? const Color(0xFFF0FDF4)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: emFalta
                                        ? const Color(0xFFFECACA)
                                        : (marcado && !ehConcluido)
                                        ? const Color(0xFFBBF7D0)
                                        : const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(ehCompactoLista ? 8.0 : 10.0),
                                  child: Row(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.center,
                                    children: [
                                      MiniaturaProdutoZoom(
                                        imagemUrl: (itemMap['imagem_url'] ??
                                                itemMap['produto_imagem'] ??
                                                itemMap['foto_url'])
                                            ?.toString(),
                                        nomeProduto: nomeItem,
                                        subtitulo: [
                                          if ((infoQtd['textoPrincipal'] ?? '')
                                              .toString()
                                              .trim()
                                              .isNotEmpty)
                                            infoQtd['textoPrincipal']
                                                .toString()
                                                .trim(),
                                          if (observacaoCorte.isNotEmpty)
                                            'CORTE: ${observacaoCorte.toUpperCase()}',
                                        ].join(' - '),
                                        tamanho: ehCompactoLista ? 58 : 76,
                                      ),
                                      SizedBox(width: ehCompactoLista ? 10 : 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              nomeItem,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: emFalta
                                                    ? const Color(0xFF991B1B)
                                                    : const Color(0xFF0F172A),
                                                decoration:
                                                (marcado && !ehConcluido) ||
                                                    emFalta
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                              children: [
                                                // SELO DE QUANTIDADE / PESO
                                                Container(
                                                  padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: ehPesavel
                                                        ? const Color(
                                                      0xFFFFF7ED,
                                                    )
                                                        : const Color(
                                                      0xFFEFF6FF,
                                                    ),
                                                    borderRadius:
                                                    BorderRadius.circular(
                                                      6,
                                                    ),
                                                    border: Border.all(
                                                      color: ehPesavel
                                                          ? const Color(
                                                        0xFFFED7AA,
                                                      )
                                                          : const Color(
                                                        0xFFBFDBFE,
                                                      ),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                    MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        ehPesavel
                                                            ? Icons
                                                            .scale_rounded
                                                            : Icons
                                                            .shopping_bag_outlined,
                                                        size: 13,
                                                        color: ehPesavel
                                                            ? const Color(
                                                          0xFFC2410C,
                                                        )
                                                            : const Color(
                                                          0xFF1D4ED8,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        textoQuantidade,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                          FontWeight.w800,
                                                          color: ehPesavel
                                                              ? const Color(
                                                            0xFF9A3412,
                                                          )
                                                              : const Color(
                                                            0xFF1E40AF,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Text(
                                                  'Unit: R\$ ${precoUnit.toStringAsFixed(2).replaceAll('.', ',')} • Sub: R\$ ${subtotalItem.toStringAsFixed(2).replaceAll('.', ',')}',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                              ],
                                            ),

                                            // 🥩 / 🍌 SELO DE CORTE OU MATURAÇÃO
                                            if (observacaoCorte.isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Builder(
                                                builder: (context) {
                                                  final obsUpper =
                                                  observacaoCorte
                                                      .toUpperCase();
                                                  final bool ehMaturacao =
                                                  obsUpper.startsWith(
                                                    'MATURAÇÃO:',
                                                  );
                                                  final String textoBadge =
                                                  (ehMaturacao ||
                                                      obsUpper.startsWith(
                                                        'CORTE:',
                                                      ))
                                                      ? obsUpper
                                                      : 'CORTE: $obsUpper';

                                                  return Container(
                                                    padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 9,
                                                      vertical: 4,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: ehMaturacao
                                                          ? const Color(
                                                        0xFFF0FDF4,
                                                      )
                                                          : const Color(
                                                        0xFFFEF2F2,
                                                      ),
                                                      borderRadius:
                                                      BorderRadius.circular(
                                                        6,
                                                      ),
                                                      border: Border.all(
                                                        color: ehMaturacao
                                                            ? const Color(
                                                          0xFF86EFAC,
                                                        )
                                                            : const Color(
                                                          0xFFFCA5A5,
                                                        ),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                      MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          ehMaturacao
                                                              ? Icons
                                                              .check_circle_outline_rounded
                                                              : Icons
                                                              .content_cut_rounded,
                                                          size: 13,
                                                          color: ehMaturacao
                                                              ? const Color(
                                                            0xFF15803D,
                                                          )
                                                              : const Color(
                                                            0xFFDC2626,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 5,
                                                        ),
                                                        Flexible(
                                                          child: Text(
                                                            textoBadge,
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                              FontWeight
                                                                  .w800,
                                                              color: ehMaturacao
                                                                  ? const Color(
                                                                0xFF14532D,
                                                              )
                                                                  : const Color(
                                                                0xFF991B1B,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                },
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (podeFinalizar)
                                        Wrap(
                                          direction: ehCompactoLista
                                              ? Axis.vertical
                                              : Axis.horizontal,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Tooltip(
                                              message:
                                              'Marcar item em falta e avisar cliente',
                                              child: IconButton(
                                                padding: ehCompactoLista
                                                    ? EdgeInsets.zero
                                                    : null,
                                                constraints: ehCompactoLista
                                                    ? const BoxConstraints(
                                                        minWidth: 36,
                                                        minHeight: 36,
                                                      )
                                                    : null,
                                                visualDensity: ehCompactoLista
                                                    ? VisualDensity.compact
                                                    : VisualDensity.standard,
                                                icon: Icon(
                                                  emFalta
                                                      ? Icons
                                                      .report_problem_rounded
                                                      : Icons
                                                      .report_problem_outlined,
                                                  color: emFalta
                                                      ? const Color(0xFFDC2626)
                                                      : const Color(0xFF94A3B8),
                                                  size: 22,
                                                ),
                                                onPressed: () {
                                                  setState(() {
                                                    final novoEstadoFalta =
                                                    !emFalta;
                                                    _itensFaltantes[pedidoId]![itemId] =
                                                        novoEstadoFalta;
                                                    if (novoEstadoFalta) {
                                                      _checklistItens[pedidoId]![itemId] =
                                                      false;
                                                    }
                                                  });
                                                  if (_itensFaltantes[pedidoId]![itemId] ==
                                                      true) {
                                                    _abrirWhatsAppCliente(
                                                      pedido,
                                                      itemFaltanteNome:
                                                      nomeItem,
                                                    );
                                                  }
                                                },
                                              ),
                                            ),
                                            Transform.scale(
                                              scale: ehCompactoLista ? 1.05 : 1.15,
                                              child: Checkbox(
                                                materialTapTargetSize: ehCompactoLista
                                                    ? MaterialTapTargetSize.shrinkWrap
                                                    : null,
                                                visualDensity: ehCompactoLista
                                                    ? VisualDensity.compact
                                                    : VisualDensity.standard,
                                                value: marcado,
                                                activeColor: const Color(
                                                  0xFF059669,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                  BorderRadius.circular(5),
                                                ),
                                                onChanged: !emFalta
                                                    ? (bool? val) {
                                                  setState(() {
                                                    _checklistItens[pedidoId]![itemId] =
                                                        val ?? false;
                                                  });
                                                }
                                                    : null,
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        );
                      }),

                      const SizedBox(height: 12),

                      // BOTÕES DE AÇÃO DO PEDIDO
                      if (podeIniciar)
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1D4ED8),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => _atualizarStatusPedido(
                              pedidoId,
                              'EM_SEPARACAO',
                            ),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 20,
                            ),
                            label: const Text(
                              'INICIAR SEPARAÇÃO',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),

                      if (podeFinalizar)
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () =>
                                _atualizarStatusPedido(pedidoId, 'SEPARADO'),
                            icon: const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 20,
                            ),
                            label: const Text(
                              'FINALIZAR SEPARAÇÃO',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoPill(IconData icon, String texto, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            texto,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
