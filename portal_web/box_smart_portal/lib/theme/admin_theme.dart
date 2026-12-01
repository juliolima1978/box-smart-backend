import 'package:flutter/material.dart';

class AppColors {
  // --- PALETA PRINCIPAL MGBE TECH DARK ---
  static const Color fundo = Color(0xFF080C14);           // Preto Azul-Noturno Profundo
  static const Color superficie = Color(0xFF111827);      // Azul-Ardósia Escuro (Cards, Modais, Sidebar)
  static const Color superficieElevada = Color(0xFF182234); // Hover / Inputs / Cabeçalhos de Tabela
  static const Color borda = Color(0xFF1F2937);           // Bordas sutis e divisores

  // --- CORES DE AÇÃO E DESTAQUE ---
  static const Color primaria = Color(0xFF2563EB);        // Azul Royal Vibrante (Botões CTA)
  static const Color primariaClara = Color(0xFF1E3A8A);   // Azul Profundo (compatibilidade com cabeçalhos)
  static const Color destaqueInicio = Color(0xFF6366F1);  // Índigo (início do gradiente)
  static const Color destaqueFim = Color(0xFF38BDF8);     // Ciano / Celeste (fim do gradiente)

  // --- TIPOGRAFIA ---
  static const Color textoPrincipal = Color(0xFFFFFFFF);  // Branco Puro
  static const Color textoSecundario = Color(0xFF9CA3AF); // Cinza Prata Suave
  static const Color textoDesabilitado = Color(0xFF6B7280);

  // --- STATUS SEMÂNTICOS ---
  static const Color sucesso = Color(0xFF10B981);         // Verde Esmeralda (Badge "Online / Ativo")
  static const Color alerta = Color(0xFFF59E0B);          // Âmbar (Pendente / Separação)
  static const Color erro = Color(0xFFEF4444);            // Vermelho (Cancelado / Crítico)

  // --- GRADIENTE ASSINATURA MGBE TECH ---
  static const LinearGradient gradienteDestaque = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [destaqueInicio, destaqueFim],
  );
}

class AdminTheme {
  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: AppColors.primaria,
      onPrimary: Colors.white,
      secondary: AppColors.destaqueFim,
      onSecondary: AppColors.fundo,
      tertiary: AppColors.destaqueInicio,
      surface: AppColors.superficie,
      onSurface: AppColors.textoPrincipal,
      error: AppColors.erro,
      onError: Colors.white,
      outline: AppColors.borda,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.fundo,
      canvasColor: AppColors.superficie,
      dividerColor: AppColors.borda,

      // APP BAR
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.fundo,
        foregroundColor: AppColors.textoPrincipal,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: AppColors.textoPrincipal,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.2,
        ),
        iconTheme: IconThemeData(color: AppColors.textoPrincipal),
      ),

      // CARDS (Painéis, KPIs, Blocos)
      cardTheme: CardThemeData(
        color: AppColors.superficie,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borda, width: 1),
        ),
      ),

      // BOTÕES PRINCIPAIS (Azul Royal)
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaria,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.borda,
          disabledForegroundColor: AppColors.textoDesabilitado,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),

      // BOTÕES SECUNDÁRIOS ("Conhecer Soluções" / Cancelar)
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.superficie,
          foregroundColor: AppColors.textoPrincipal,
          side: const BorderSide(color: AppColors.borda, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.destaqueFim,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),

      // INPUTS / CAMPOS DE BUSCA E FORMULÁRIOS
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.superficie,
        hintStyle: const TextStyle(color: AppColors.textoSecundario, fontSize: 13),
        labelStyle: const TextStyle(color: AppColors.textoSecundario, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borda),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borda),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primaria, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.erro),
        ),
      ),

      // TABELAS DE DADOS (Pedidos, Produtos, Clientes)
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(AppColors.superficieElevada),
        dataRowColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered)) {
            return AppColors.superficieElevada.withValues(alpha: 0.6);
          }
          return AppColors.superficie;
        }),
        headingTextStyle: const TextStyle(
          color: AppColors.textoSecundario,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
        dataTextStyle: const TextStyle(
          color: AppColors.textoPrincipal,
          fontSize: 13,
        ),
        dividerThickness: 1,
      ),

      // DIALOGS E MODAIS
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borda),
        ),
        titleTextStyle: const TextStyle(
          color: AppColors.textoPrincipal,
          fontSize: 17,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: const TextStyle(
          color: AppColors.textoSecundario,
          fontSize: 14,
        ),
      ),

      // CHIPS / FILTROS DE STATUS
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.superficie,
        selectedColor: AppColors.primaria.withValues(alpha: 0.22),
        disabledColor: AppColors.borda,
        side: const BorderSide(color: AppColors.borda),
        labelStyle: const TextStyle(color: AppColors.textoPrincipal, fontSize: 12),
        secondaryLabelStyle: const TextStyle(
          color: AppColors.destaqueFim,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),

      // NAVIGATION RAIL / DRAWER (Menu Lateral do Portal)
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: AppColors.superficie,
        indicatorColor: Color(0x332563EB),
        selectedIconTheme: IconThemeData(color: AppColors.destaqueFim),
        unselectedIconTheme: IconThemeData(color: AppColors.textoSecundario),
        selectedLabelTextStyle: TextStyle(
          color: AppColors.textoPrincipal,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: AppColors.textoSecundario,
          fontSize: 12,
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.borda,
        thickness: 1,
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.superficieElevada,
        contentTextStyle: const TextStyle(color: AppColors.textoPrincipal),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.borda),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}