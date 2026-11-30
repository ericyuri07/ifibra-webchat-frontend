enum Autor { cliente, bot, atendente, sistema }

Autor autorDe(String? s) => Autor.values.firstWhere((a) => a.name == s, orElse: () => Autor.bot);

enum StatusAtendimento { bot, fila, atendimento, encerrado }

StatusAtendimento statusDe(String? s) =>
    StatusAtendimento.values.firstWhere((a) => a.name == s, orElse: () => StatusAtendimento.bot);

enum TipoMidia { audio, video, imagem, arquivo }

class Arquivo {
  final String url;
  final String nome;
  final String tipo;

  /// Versão MP3 de um áudio (o back-end converte OGG/WebM para quem não toca esses formatos).
  final String? urlMp3;
  const Arquivo({required this.url, required this.nome, this.tipo = '', this.urlMp3});

  factory Arquivo.fromJson(Map<String, dynamic> j) => Arquivo(
        url: '${j['url'] ?? ''}',
        nome: '${j['nome'] ?? 'arquivo'}',
        tipo: '${j['tipo'] ?? ''}',
        urlMp3: j['urlMp3'] as String?,
      );
  Map<String, dynamic> toJson() => {'url': url, 'nome': nome, 'tipo': tipo, if (urlMp3 != null) 'urlMp3': urlMp3};

  /// Decide pelo tipo MIME e, se vier vazio ou genérico, pela extensão.
  TipoMidia get midia {
    final t = tipo.toLowerCase();
    final m = RegExp(r'\.([a-z0-9]+)$', caseSensitive: false).firstMatch((nome.isNotEmpty ? nome : url).split('?').first);
    final ext = m?.group(1)?.toLowerCase() ?? '';
    if (t.startsWith('audio/') || const ['ogg', 'oga', 'opus', 'mp3', 'm4a', 'aac', 'wav', 'weba'].contains(ext)) {
      return TipoMidia.audio;
    }
    if (t.startsWith('video/') || const ['mp4', 'mov', 'm4v'].contains(ext)) return TipoMidia.video;
    if (t.startsWith('image/') || const ['png', 'jpg', 'jpeg', 'gif', 'webp'].contains(ext)) return TipoMidia.imagem;
    if (ext == 'webm') return t.startsWith('video/') ? TipoMidia.video : TipoMidia.audio;
    return TipoMidia.arquivo;
  }
}

class Opcao {
  final String id;
  final String label;
  const Opcao(this.id, this.label);
  factory Opcao.fromJson(Map<String, dynamic> j) => Opcao('${j['id']}', '${j['label']}');
}

enum EstadoEnvio { enviando, enviado, falhou }

class Mensagem {
  final String id;
  final Autor autor;
  final String? nome;
  final String? texto;
  final Arquivo? arquivo;
  final List<Opcao> opcoes;
  final DateTime data;
  EstadoEnvio estado;

  /// Bytes do anexo enviado por este aparelho (prévia e nova tentativa antes da confirmação).
  final List<int>? bytesLocais;

  Mensagem({
    required this.id,
    required this.autor,
    this.nome,
    this.texto,
    this.arquivo,
    this.opcoes = const [],
    DateTime? data,
    this.estado = EstadoEnvio.enviado,
    this.bytesLocais,
  }) : data = data ?? DateTime.now();

  factory Mensagem.fromJson(Map<String, dynamic> j) => Mensagem(
        id: '${j['id']}',
        autor: autorDe(j['autor'] as String?),
        nome: j['nome'] as String?,
        texto: j['texto'] as String?,
        arquivo: j['arquivo'] is Map ? Arquivo.fromJson(Map<String, dynamic>.from(j['arquivo'] as Map)) : null,
        opcoes: (j['opcoes'] as List? ?? [])
            .whereType<Map>()
            .map((o) => Opcao.fromJson(Map<String, dynamic>.from(o)))
            .toList(),
        data: DateTime.tryParse('${j['data']}')?.toLocal(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'autor': autor.name,
        if (nome != null) 'nome': nome,
        if (texto != null) 'texto': texto,
        if (arquivo != null && !arquivo!.url.startsWith('blob:')) 'arquivo': arquivo!.toJson(),
        'data': data.toUtc().toIso8601String(),
      };
}

class Atendente {
  final String nome;
  const Atendente(this.nome);
}

class Atualizacao {
  final List<Mensagem> mensagens;
  final StatusAtendimento status;
  final Atendente? atendente;
  final String? cursor;
  const Atualizacao({required this.mensagens, required this.status, this.atendente, this.cursor});

  factory Atualizacao.fromJson(Map<String, dynamic> j) => Atualizacao(
        mensagens: (j['mensagens'] as List? ?? [])
            .whereType<Map>()
            .map((m) => Mensagem.fromJson(Map<String, dynamic>.from(m)))
            .toList(),
        status: statusDe(j['status'] as String?),
        atendente: j['atendente'] is Map ? Atendente('${(j['atendente'] as Map)['nome'] ?? 'Atendente'}') : null,
        cursor: j['cursor']?.toString(),
      );
}

class Aviso {
  final String id;
  final String tipo; // massiva | manutencao
  final String regiao;
  final String? mensagem;
  final DateTime? previsao;
  const Aviso({required this.id, required this.tipo, required this.regiao, this.mensagem, this.previsao});

  factory Aviso.fromJson(Map<String, dynamic> j) => Aviso(
        id: '${j['id']}',
        tipo: '${j['tipo'] ?? 'massiva'}',
        regiao: '${j['regiao'] ?? ''}',
        mensagem: j['mensagem'] as String?,
        previsao: j['previsao'] == null ? null : DateTime.tryParse('${j['previsao']}')?.toLocal(),
      );
}
