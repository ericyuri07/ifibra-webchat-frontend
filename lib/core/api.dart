import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config.dart';
import 'models.dart';

class ApiException implements Exception {
  final int status;
  final String mensagem;
  ApiException(this.status, this.mensagem);
  @override
  String toString() => 'ApiException($status): $mensagem';
}

class NovoAtendimento {
  final String id;
  final StatusAtendimento status;
  final String? cursor;
  final String? chaveCliente;
  NovoAtendimento(this.id, this.status, this.cursor, this.chaveCliente);
}

class Sessao {
  final String? nomeCliente;
  final String? atendimentoId;
  final StatusAtendimento? status;
  final String? cursor;
  final Atendente? atendente;
  final List<Mensagem> mensagens;
  Sessao({this.nomeCliente, this.atendimentoId, this.status, this.cursor, this.atendente, this.mensagens = const []});
}

/// Única camada que fala com o back-end Laravel (que por sua vez fala com o Opa).
class ChatApi {
  final String base;
  final http.Client _http;
  ChatApi({String? baseUrl, http.Client? client})
      : base = _absoluta(baseUrl ?? AppConfig.apiBaseUrl).replaceAll(RegExp(r'/$'), ''),
        _http = client ?? http.Client();

  /// Na web, API_BASE_URL pode ser relativo ("/webchat"): vale o mesmo endereço da página.
  static String _absoluta(String u) => u.startsWith('/') ? Uri.base.resolve(u).toString() : u;

  Uri _u(String path, [Map<String, String>? q]) => Uri.parse('$base$path').replace(queryParameters: q);

  Future<dynamic> _json(http.BaseResponse res, String corpo) async {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String msg = 'HTTP ${res.statusCode}';
      try {
        final j = jsonDecode(corpo);
        if (j is Map && j['error'] != null) msg = '${j['error']}';
        if (j is Map && j['message'] != null && j['error'] == null) msg = '${j['message']}';
      } catch (_) {}
      throw ApiException(res.statusCode, msg);
    }
    if (res.statusCode == 204 || corpo.isEmpty) return null;
    return jsonDecode(corpo);
  }

  Future<dynamic> _get(String path, [Map<String, String>? q]) async {
    final r = await _http.get(_u(path, q), headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 40));
    return _json(r, utf8.decode(r.bodyBytes));
  }

  Future<dynamic> _post(String path, [Map<String, dynamic>? body]) async {
    final r = await _http
        .post(_u(path),
            headers: {'Accept': 'application/json', 'Content-Type': 'application/json'},
            body: jsonEncode(body ?? const {}))
        .timeout(const Duration(seconds: 30));
    return _json(r, utf8.decode(r.bodyBytes));
  }

  /// Cria o atendimento na 1ª mensagem do cliente.
  Future<NovoAtendimento> iniciarAtendimento({String? origem, String? token, String? chaveCliente}) async {
    final j = await _post('/atendimentos', {
      'origem': ?origem,
      'token': ?token,
      'cliente': ?chaveCliente,
    }) as Map;
    return NovoAtendimento('${j['id']}', statusDe(j['status'] as String?), j['cursor']?.toString(), j['cliente'] as String?);
  }

  Future<Atualizacao> buscarAtualizacoes(String id, String? cursor, {StatusAtendimento? status}) async {
    final j = await _get('/atendimentos/${Uri.encodeComponent(id)}/atualizacoes', {
      'desde': ?cursor,
      'status': ?status?.name,
    });
    return Atualizacao.fromJson(Map<String, dynamic>.from(j as Map));
  }

  Future<Atualizacao> historico(String id) async {
    final j = await _get('/atendimentos/${Uri.encodeComponent(id)}');
    return Atualizacao.fromJson(Map<String, dynamic>.from(j as Map));
  }

  Future<Mensagem> enviarTexto(String id, {required String texto, String? opcaoId, required String idLocal}) async {
    final j = await _post('/atendimentos/${Uri.encodeComponent(id)}/mensagens', {
      'texto': texto,
      'opcaoId': ?opcaoId,
      'idLocal': idLocal,
    });
    return Mensagem.fromJson(Map<String, dynamic>.from(j as Map));
  }

  Future<Mensagem> enviarArquivo(String id,
      {required List<int> bytes, required String nome, required String tipo, String? texto, required String idLocal}) async {
    final req = http.MultipartRequest('POST', _u('/atendimentos/${Uri.encodeComponent(id)}/mensagens'))
      ..headers['Accept'] = 'application/json'
      ..fields['idLocal'] = idLocal;
    if (texto != null && texto.isNotEmpty) req.fields['texto'] = texto;
    req.files.add(http.MultipartFile.fromBytes('arquivo', bytes, filename: nome, contentType: _mediaType(tipo)));
    final res = await _http.send(req).timeout(const Duration(minutes: 2));
    final corpo = await res.stream.bytesToString();
    final j = await _json(res, corpo);
    return Mensagem.fromJson(Map<String, dynamic>.from(j as Map));
  }

  Future<void> encerrar(String id) => _post('/atendimentos/${Uri.encodeComponent(id)}/encerrar');

  Future<Sessao?> retomarSessao(String token) async {
    try {
      final j = Map<String, dynamic>.from(await _get('/sessao', {'t': token}) as Map);
      final at = j['atendimento'] is Map ? Map<String, dynamic>.from(j['atendimento'] as Map) : null;
      final up = at == null ? null : Atualizacao.fromJson(at);
      return Sessao(
        nomeCliente: j['cliente'] is Map ? (j['cliente'] as Map)['nome'] as String? : null,
        atendimentoId: at?['id'] as String?,
        status: up?.status,
        cursor: up?.cursor,
        atendente: up?.atendente,
        mensagens: up?.mensagens ?? const [],
      );
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<void> registrarPush(String atendimentoId, {Map<String, dynamic>? inscricaoWeb, String? tokenFcm}) => _post(
        '/push/inscricao',
        tokenFcm != null
            ? {'atendimentoId': atendimentoId, 'tipo': 'fcm', 'token': tokenFcm}
            : {'atendimentoId': atendimentoId, 'tipo': 'webpush', 'inscricao': inscricaoWeb},
      );

  Future<List<Aviso>> buscarAvisos() async {
    final j = await _get('/avisos');
    return (j as List? ?? []).whereType<Map>().map((a) => Aviso.fromJson(Map<String, dynamic>.from(a))).toList();
  }
}

MediaType? _mediaType(String tipo) {
  try {
    return MediaType.parse(tipo.split(';').first.trim());
  } catch (_) {
    return null;
  }
}
