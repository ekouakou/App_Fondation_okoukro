import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../models/rapport.dart';
import '../services/export_service.dart';
import '../services/firebase_service.dart';
import '../services/theme_service.dart';
import '../widgets/custom_sliver_app_bar.dart';
import '../widgets/loading_widget.dart';

/// Écran d'affichage du PDF d'un rapport (ex: rapport de cotisation).
/// Le PDF est généré à la volée puis affiché avec les actions natives
/// d'impression / partage / sauvegarde fournies par PdfPreview.
class RapportPdfViewerScreen extends StatefulWidget {
  final Rapport rapport;

  const RapportPdfViewerScreen({Key? key, required this.rapport}) : super(key: key);

  @override
  State<RapportPdfViewerScreen> createState() => _RapportPdfViewerScreenState();
}

class _RapportPdfViewerScreenState extends State<RapportPdfViewerScreen> {
  // Mis en cache une seule fois : PdfPreview régénère (et re-rasterise) tout
  // le document dès que la référence de son callback `build` change. Un
  // closure recréé à chaque rebuild (ex: ConsumerWidget + ref.watch) déclenche
  // donc une regénération complète à chaque frame, ce qui rendait l'affichage
  // extrêmement lent. En figeant le Future et en passant une méthode d'instance
  // (tear-off stable), le PDF n'est généré qu'une seule fois.
  late final Future<Uint8List> _pdfBytesFuture;

  @override
  void initState() {
    super.initState();
    _pdfBytesFuture = _genererPdf();
  }

  Future<Uint8List> _genererPdf() async {
    final adherents = await FirebaseService.getAllAdherents();
    return ExportService.genererRapportPdfBytes(widget.rapport, adherents);
  }

  Future<Uint8List> _build(PdfPageFormat format) => _pdfBytesFuture;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = ThemeService().isDarkMode;
    final backgroundColor = isDarkMode ? const Color(0xFF0F1115) : Colors.white;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CustomSliverAppBar(
        title: widget.rapport.titre,
        isSliver: false,
      ),
      body: PdfPreview(
        build: _build,
        pdfFileName: '${widget.rapport.titre.replaceAll(' ', '_')}.pdf',
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        loadingWidget: LoadingWidget(message: 'Préparation du PDF...'),
        // Fond uni derrière les pages (au lieu du dégradé gris par défaut)
        // et pages sans ombre portée (au lieu de l'ombre par défaut du package).
        scrollViewDecoration: BoxDecoration(color: backgroundColor),
        pdfPreviewPageDecoration: const BoxDecoration(color: Colors.white),
      ),
    );
  }
}
