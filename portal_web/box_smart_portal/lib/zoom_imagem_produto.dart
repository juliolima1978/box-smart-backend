import 'package:flutter/material.dart';

void abrirZoomImagemProduto(
  BuildContext context, {
  required String imagemUrl,
  required String nomeProduto,
  String? subtitulo,
}) {
  showDialog(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black87,
    builder: (context) => _DialogZoomProduto(
      imagemUrl: imagemUrl,
      nomeProduto: nomeProduto,
      subtitulo: subtitulo,
    ),
  );
}

class MiniaturaProdutoZoom extends StatelessWidget {
  final String? imagemUrl;
  final String nomeProduto;
  final String? subtitulo;
  final double tamanho;

  const MiniaturaProdutoZoom({
    super.key,
    required this.imagemUrl,
    required this.nomeProduto,
    this.subtitulo,
    this.tamanho = 56,
  });

  @override
  Widget build(BuildContext context) {
    final String urlLimpa = (imagemUrl ?? '').trim();
    final bool temImagem =
        urlLimpa.startsWith('http://') || urlLimpa.startsWith('https://');

    if (!temImagem) {
      return Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Icon(
          Icons.shopping_bag_outlined,
          color: Color(0xFF94A3B8),
        ),
      );
    }

    return Tooltip(
      message: 'Clique para ampliar a foto',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => abrirZoomImagemProduto(
            context,
            imagemUrl: urlLimpa,
            nomeProduto: nomeProduto,
            subtitulo: subtitulo,
          ),
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: tamanho,
                  height: tamanho,
                  color: Colors.white,
                  child: Image.network(
                    urlLimpa,
                    width: tamanho,
                    height: tamanho,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: const Color(0xFFF1F5F9),
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: const Color(0xA6000000),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(
                    Icons.zoom_in_rounded,
                    size: 13,
                    color: Colors.white,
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

class _DialogZoomProduto extends StatefulWidget {
  final String imagemUrl;
  final String nomeProduto;
  final String? subtitulo;

  const _DialogZoomProduto({
    required this.imagemUrl,
    required this.nomeProduto,
    this.subtitulo,
  });

  @override
  State<_DialogZoomProduto> createState() => _DialogZoomProdutoState();
}

class _DialogZoomProdutoState extends State<_DialogZoomProduto> {
  final TransformationController _transformController =
      TransformationController();
  Offset? _ultimoToque;

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _alternarDuploClique() {
    final double escalaAtual = _transformController.value.getMaxScaleOnAxis();
    if (escalaAtual > 1.05) {
      _transformController.value = Matrix4.identity();
      return;
    }

    const double escala = 2.5;
    final Offset p = _ultimoToque ?? Offset.zero;
    _transformController.value = Matrix4.identity()
      ..setEntry(0, 0, escala)
      ..setEntry(1, 1, escala)
      ..setEntry(0, 3, -p.dx * (escala - 1))
      ..setEntry(1, 3, -p.dy * (escala - 1));
  }

  void _aplicarZoomNoCentro(double novaEscala, Size area) {
    final double escala = novaEscala.clamp(1.0, 4.0);
    if (escala <= 1.01) {
      _transformController.value = Matrix4.identity();
      return;
    }
    _transformController.value = Matrix4.identity()
      ..setEntry(0, 0, escala)
      ..setEntry(1, 1, escala)
      ..setEntry(0, 3, -area.width * (escala - 1) / 2)
      ..setEntry(1, 3, -area.height * (escala - 1) / 2);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.nomeProduto,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.subtitulo != null &&
                            widget.subtitulo!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              widget.subtitulo!,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar',
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Flexible(
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final Size area = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: GestureDetector(
                            onDoubleTapDown: (d) =>
                                _ultimoToque = d.localPosition,
                            onDoubleTap: _alternarDuploClique,
                            child: InteractiveViewer(
                              transformationController: _transformController,
                              minScale: 1.0,
                              maxScale: 4.0,
                              boundaryMargin: const EdgeInsets.all(40),
                              child: Center(
                                child: Image.network(
                                  widget.imagemUrl,
                                  fit: BoxFit.contain,
                                  loadingBuilder: (context, child, progress) {
                                    if (progress == null) return child;
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  },
                                  errorBuilder: (_, _, _) => const Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 64,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Material(
                            color: const Color(0xD90F172A),
                            borderRadius: BorderRadius.circular(8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Reduzir zoom',
                                  icon: const Icon(
                                    Icons.remove_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    final atual = _transformController.value
                                        .getMaxScaleOnAxis();
                                    _aplicarZoomNoCentro(atual - 0.5, area);
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Restaurar 1x',
                                  icon: const Icon(
                                    Icons.fit_screen_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  onPressed: () =>
                                      _aplicarZoomNoCentro(1.0, area),
                                ),
                                IconButton(
                                  tooltip: 'Aumentar zoom',
                                  icon: const Icon(
                                    Icons.add_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    final atual = _transformController.value
                                        .getMaxScaleOnAxis();
                                    _aplicarZoomNoCentro(atual + 0.5, area);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(10),
              child: Text(
                'Duplo clique, scroll ou use os botoes para aproximar e arraste para mover.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}