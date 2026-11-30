import 'package:flutter_test/flutter_test.dart';
import 'package:ifibra_chat/core/estado.dart';
import 'package:ifibra_chat/core/models.dart';

void main() {
  test('tipo de mídia pelo MIME ou pela extensão', () {
    expect(const Arquivo(url: 'x', nome: 'voz.ogg').midia, TipoMidia.audio);
    expect(const Arquivo(url: 'x', nome: 'audio-1.webm', tipo: 'audio/webm').midia, TipoMidia.audio);
    expect(const Arquivo(url: 'x', nome: 'foto', tipo: 'image/png').midia, TipoMidia.imagem);
    expect(const Arquivo(url: 'x', nome: 'boleto.pdf').midia, TipoMidia.arquivo);
  });

  test('mensagem do back-end', () {
    final m = Mensagem.fromJson({
      'id': 'a1',
      'autor': 'atendente',
      'nome': 'Carla',
      'texto': 'Oi',
      'arquivo': {'url': 'https://x/voz.ogg', 'nome': 'voz.ogg', 'tipo': 'audio/ogg', 'urlMp3': 'https://x/a1.mp3'},
      'data': '2026-11-30T18:00:00.000Z',
    });
    expect(m.autor, Autor.atendente);
    expect(m.arquivo!.urlMp3, 'https://x/a1.mp3');
  });

  test('conversa nova mantém o mesmo cliente', () {
    final e = EstadoChat(atendimentoId: 'x', chaveCliente: 'chave', token: 't', som: false);
    final n = e.novaConversa();
    expect(n.atendimentoId, isNull);
    expect(n.chaveCliente, 'chave');
    expect(n.token, 't');
    expect(n.som, isFalse);
  });

  test('estado salvo há mais de 24 h começa conversa nova', () {
    final e = EstadoChat.fromJson({'atendimentoId': 'x', 'chaveCliente': 'c', 'atualizadoEm': 0});
    expect(e.atendimentoId, isNull);
    expect(e.chaveCliente, 'c');
  });
}
