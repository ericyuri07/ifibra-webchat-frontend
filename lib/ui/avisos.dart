import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'balao.dart';

/// Alerta no topo do chat quando há massiva/manutenção (GET /avisos).
class AvisosRede extends StatefulWidget {
  final List<Aviso> avisos;
  final VoidCallback onFechar;
  const AvisosRede({super.key, required this.avisos, required this.onFechar});

  @override
  State<AvisosRede> createState() => _AvisosRedeState();
}

class _AvisosRedeState extends State<AvisosRede> {
  bool _aberto = false;

  String _previsao(DateTime d) {
    final hoje = DateTime.now();
    final amanha = hoje.add(const Duration(days: 1));
    bool mesmoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    if (mesmoDia(d, hoje)) return 'hoje às ${hora(d)}';
    if (mesmoDia(d, amanha)) return 'amanhã às ${hora(d)}';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} às ${hora(d)}';
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.avisos;
    final massiva = a.any((x) => x.tipo != 'manutencao');
    final tipo = massiva ? 'Instabilidade' : 'Manutenção';
    final resumo = a.length == 1 ? '$tipo em ${a.first.regiao}' : '$tipo em ${a.length} regiões';
    final sub = _aberto
        ? 'Toque para ocultar'
        : a.length == 1 && a.first.previsao != null
            ? 'Previsão de normalização: ${_previsao(a.first.previsao!)}'
            : 'Já estamos trabalhando nisso · ver detalhes';
    final cor = massiva ? const Color(0xFFB3261E) : const Color(0xFF8A5300);
    final fundo = massiva ? const Color(0xFFFDECEA) : const Color(0xFFFFF4E5);

    return Material(
      color: fundo,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _aberto = !_aberto),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                child: Row(children: [
                  Icon(massiva ? Icons.warning_amber_rounded : Icons.build_outlined, color: cor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(resumo, style: TextStyle(fontWeight: FontWeight.w700, color: cor)),
                      Text(sub, style: TextStyle(fontSize: 12, color: cor)),
                    ]),
                  ),
                  Icon(_aberto ? Icons.expand_less : Icons.expand_more, color: cor),
                ]),
              ),
            ),
          ),
          IconButton(onPressed: widget.onFechar, icon: Icon(Icons.close, color: cor), tooltip: 'Fechar aviso'),
        ]),
        if (_aberto)
          for (final x in a)
            Padding(
              padding: const EdgeInsets.fromLTRB(48, 0, 16, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x.regiao} · ${x.tipo == 'manutencao' ? 'Manutenção' : 'Massiva'}',
                    style: TextStyle(fontWeight: FontWeight.w600, color: cor)),
                if (x.mensagem != null) Text(x.mensagem!, style: TextStyle(color: cor)),
                if (x.previsao != null) Text('Previsão: ${_previsao(x.previsao!)}', style: TextStyle(fontSize: 12, color: cor)),
              ]),
            ),
      ]),
    );
  }
}
