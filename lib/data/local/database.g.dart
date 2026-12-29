// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $CategoriasTable extends Categorias
    with TableInfo<$CategoriasTable, CategoriaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriasTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tipoMeta = const VerificationMeta('tipo');
  @override
  late final GeneratedColumn<String> tipo = GeneratedColumn<String>(
    'tipo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extIdMeta = const VerificationMeta('extId');
  @override
  late final GeneratedColumn<String> extId = GeneratedColumn<String>(
    'ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeMeta = const VerificationMeta('nome');
  @override
  late final GeneratedColumn<String> nome = GeneratedColumn<String>(
    'nome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ordemMeta = const VerificationMeta('ordem');
  @override
  late final GeneratedColumn<int> ordem = GeneratedColumn<int>(
    'ordem',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _adultoMeta = const VerificationMeta('adulto');
  @override
  late final GeneratedColumn<bool> adulto = GeneratedColumn<bool>(
    'adulto',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("adulto" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    listaId,
    tipo,
    extId,
    nome,
    ordem,
    adulto,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categorias';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoriaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('tipo')) {
      context.handle(
        _tipoMeta,
        tipo.isAcceptableOrUnknown(data['tipo']!, _tipoMeta),
      );
    } else if (isInserting) {
      context.missing(_tipoMeta);
    }
    if (data.containsKey('ext_id')) {
      context.handle(
        _extIdMeta,
        extId.isAcceptableOrUnknown(data['ext_id']!, _extIdMeta),
      );
    } else if (isInserting) {
      context.missing(_extIdMeta);
    }
    if (data.containsKey('nome')) {
      context.handle(
        _nomeMeta,
        nome.isAcceptableOrUnknown(data['nome']!, _nomeMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeMeta);
    }
    if (data.containsKey('ordem')) {
      context.handle(
        _ordemMeta,
        ordem.isAcceptableOrUnknown(data['ordem']!, _ordemMeta),
      );
    }
    if (data.containsKey('adulto')) {
      context.handle(
        _adultoMeta,
        adulto.isAcceptableOrUnknown(data['adulto']!, _adultoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoriaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoriaRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      tipo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipo'],
      )!,
      extId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext_id'],
      )!,
      nome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome'],
      )!,
      ordem: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordem'],
      )!,
      adulto: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}adulto'],
      )!,
    );
  }

  @override
  $CategoriasTable createAlias(String alias) {
    return $CategoriasTable(attachedDatabase, alias);
  }
}

class CategoriaRow extends DataClass implements Insertable<CategoriaRow> {
  final int id;
  final String listaId;
  final String tipo;
  final String extId;
  final String nome;
  final int ordem;
  final bool adulto;
  const CategoriaRow({
    required this.id,
    required this.listaId,
    required this.tipo,
    required this.extId,
    required this.nome,
    required this.ordem,
    required this.adulto,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['lista_id'] = Variable<String>(listaId);
    map['tipo'] = Variable<String>(tipo);
    map['ext_id'] = Variable<String>(extId);
    map['nome'] = Variable<String>(nome);
    map['ordem'] = Variable<int>(ordem);
    map['adulto'] = Variable<bool>(adulto);
    return map;
  }

  CategoriasCompanion toCompanion(bool nullToAbsent) {
    return CategoriasCompanion(
      id: Value(id),
      listaId: Value(listaId),
      tipo: Value(tipo),
      extId: Value(extId),
      nome: Value(nome),
      ordem: Value(ordem),
      adulto: Value(adulto),
    );
  }

  factory CategoriaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoriaRow(
      id: serializer.fromJson<int>(json['id']),
      listaId: serializer.fromJson<String>(json['listaId']),
      tipo: serializer.fromJson<String>(json['tipo']),
      extId: serializer.fromJson<String>(json['extId']),
      nome: serializer.fromJson<String>(json['nome']),
      ordem: serializer.fromJson<int>(json['ordem']),
      adulto: serializer.fromJson<bool>(json['adulto']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'listaId': serializer.toJson<String>(listaId),
      'tipo': serializer.toJson<String>(tipo),
      'extId': serializer.toJson<String>(extId),
      'nome': serializer.toJson<String>(nome),
      'ordem': serializer.toJson<int>(ordem),
      'adulto': serializer.toJson<bool>(adulto),
    };
  }

  CategoriaRow copyWith({
    int? id,
    String? listaId,
    String? tipo,
    String? extId,
    String? nome,
    int? ordem,
    bool? adulto,
  }) => CategoriaRow(
    id: id ?? this.id,
    listaId: listaId ?? this.listaId,
    tipo: tipo ?? this.tipo,
    extId: extId ?? this.extId,
    nome: nome ?? this.nome,
    ordem: ordem ?? this.ordem,
    adulto: adulto ?? this.adulto,
  );
  CategoriaRow copyWithCompanion(CategoriasCompanion data) {
    return CategoriaRow(
      id: data.id.present ? data.id.value : this.id,
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      tipo: data.tipo.present ? data.tipo.value : this.tipo,
      extId: data.extId.present ? data.extId.value : this.extId,
      nome: data.nome.present ? data.nome.value : this.nome,
      ordem: data.ordem.present ? data.ordem.value : this.ordem,
      adulto: data.adulto.present ? data.adulto.value : this.adulto,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoriaRow(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('tipo: $tipo, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('ordem: $ordem, ')
          ..write('adulto: $adulto')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, listaId, tipo, extId, nome, ordem, adulto);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoriaRow &&
          other.id == this.id &&
          other.listaId == this.listaId &&
          other.tipo == this.tipo &&
          other.extId == this.extId &&
          other.nome == this.nome &&
          other.ordem == this.ordem &&
          other.adulto == this.adulto);
}

class CategoriasCompanion extends UpdateCompanion<CategoriaRow> {
  final Value<int> id;
  final Value<String> listaId;
  final Value<String> tipo;
  final Value<String> extId;
  final Value<String> nome;
  final Value<int> ordem;
  final Value<bool> adulto;
  const CategoriasCompanion({
    this.id = const Value.absent(),
    this.listaId = const Value.absent(),
    this.tipo = const Value.absent(),
    this.extId = const Value.absent(),
    this.nome = const Value.absent(),
    this.ordem = const Value.absent(),
    this.adulto = const Value.absent(),
  });
  CategoriasCompanion.insert({
    this.id = const Value.absent(),
    required String listaId,
    required String tipo,
    required String extId,
    required String nome,
    this.ordem = const Value.absent(),
    this.adulto = const Value.absent(),
  }) : listaId = Value(listaId),
       tipo = Value(tipo),
       extId = Value(extId),
       nome = Value(nome);
  static Insertable<CategoriaRow> custom({
    Expression<int>? id,
    Expression<String>? listaId,
    Expression<String>? tipo,
    Expression<String>? extId,
    Expression<String>? nome,
    Expression<int>? ordem,
    Expression<bool>? adulto,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (listaId != null) 'lista_id': listaId,
      if (tipo != null) 'tipo': tipo,
      if (extId != null) 'ext_id': extId,
      if (nome != null) 'nome': nome,
      if (ordem != null) 'ordem': ordem,
      if (adulto != null) 'adulto': adulto,
    });
  }

  CategoriasCompanion copyWith({
    Value<int>? id,
    Value<String>? listaId,
    Value<String>? tipo,
    Value<String>? extId,
    Value<String>? nome,
    Value<int>? ordem,
    Value<bool>? adulto,
  }) {
    return CategoriasCompanion(
      id: id ?? this.id,
      listaId: listaId ?? this.listaId,
      tipo: tipo ?? this.tipo,
      extId: extId ?? this.extId,
      nome: nome ?? this.nome,
      ordem: ordem ?? this.ordem,
      adulto: adulto ?? this.adulto,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (tipo.present) {
      map['tipo'] = Variable<String>(tipo.value);
    }
    if (extId.present) {
      map['ext_id'] = Variable<String>(extId.value);
    }
    if (nome.present) {
      map['nome'] = Variable<String>(nome.value);
    }
    if (ordem.present) {
      map['ordem'] = Variable<int>(ordem.value);
    }
    if (adulto.present) {
      map['adulto'] = Variable<bool>(adulto.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriasCompanion(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('tipo: $tipo, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('ordem: $ordem, ')
          ..write('adulto: $adulto')
          ..write(')'))
        .toString();
  }
}

class $CanaisTable extends Canais with TableInfo<$CanaisTable, CanalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CanaisTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extIdMeta = const VerificationMeta('extId');
  @override
  late final GeneratedColumn<String> extId = GeneratedColumn<String>(
    'ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeMeta = const VerificationMeta('nome');
  @override
  late final GeneratedColumn<String> nome = GeneratedColumn<String>(
    'nome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeNormMeta = const VerificationMeta(
    'nomeNorm',
  );
  @override
  late final GeneratedColumn<String> nomeNorm = GeneratedColumn<String>(
    'nome_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _numeroMeta = const VerificationMeta('numero');
  @override
  late final GeneratedColumn<int> numero = GeneratedColumn<int>(
    'numero',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _logoMeta = const VerificationMeta('logo');
  @override
  late final GeneratedColumn<String> logo = GeneratedColumn<String>(
    'logo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoriaIdMeta = const VerificationMeta(
    'categoriaId',
  );
  @override
  late final GeneratedColumn<String> categoriaId = GeneratedColumn<String>(
    'categoria_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _epgIdMeta = const VerificationMeta('epgId');
  @override
  late final GeneratedColumn<String> epgId = GeneratedColumn<String>(
    'epg_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _epgChaveMeta = const VerificationMeta(
    'epgChave',
  );
  @override
  late final GeneratedColumn<String> epgChave = GeneratedColumn<String>(
    'epg_chave',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _userAgentMeta = const VerificationMeta(
    'userAgent',
  );
  @override
  late final GeneratedColumn<String> userAgent = GeneratedColumn<String>(
    'user_agent',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _referrerMeta = const VerificationMeta(
    'referrer',
  );
  @override
  late final GeneratedColumn<String> referrer = GeneratedColumn<String>(
    'referrer',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _catchupMeta = const VerificationMeta(
    'catchup',
  );
  @override
  late final GeneratedColumn<String> catchup = GeneratedColumn<String>(
    'catchup',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ordemMeta = const VerificationMeta('ordem');
  @override
  late final GeneratedColumn<int> ordem = GeneratedColumn<int>(
    'ordem',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    listaId,
    extId,
    nome,
    nomeNorm,
    numero,
    logo,
    categoriaId,
    epgId,
    epgChave,
    url,
    userAgent,
    referrer,
    catchup,
    ordem,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'canais';
  @override
  VerificationContext validateIntegrity(
    Insertable<CanalRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('ext_id')) {
      context.handle(
        _extIdMeta,
        extId.isAcceptableOrUnknown(data['ext_id']!, _extIdMeta),
      );
    } else if (isInserting) {
      context.missing(_extIdMeta);
    }
    if (data.containsKey('nome')) {
      context.handle(
        _nomeMeta,
        nome.isAcceptableOrUnknown(data['nome']!, _nomeMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeMeta);
    }
    if (data.containsKey('nome_norm')) {
      context.handle(
        _nomeNormMeta,
        nomeNorm.isAcceptableOrUnknown(data['nome_norm']!, _nomeNormMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeNormMeta);
    }
    if (data.containsKey('numero')) {
      context.handle(
        _numeroMeta,
        numero.isAcceptableOrUnknown(data['numero']!, _numeroMeta),
      );
    }
    if (data.containsKey('logo')) {
      context.handle(
        _logoMeta,
        logo.isAcceptableOrUnknown(data['logo']!, _logoMeta),
      );
    }
    if (data.containsKey('categoria_id')) {
      context.handle(
        _categoriaIdMeta,
        categoriaId.isAcceptableOrUnknown(
          data['categoria_id']!,
          _categoriaIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_categoriaIdMeta);
    }
    if (data.containsKey('epg_id')) {
      context.handle(
        _epgIdMeta,
        epgId.isAcceptableOrUnknown(data['epg_id']!, _epgIdMeta),
      );
    }
    if (data.containsKey('epg_chave')) {
      context.handle(
        _epgChaveMeta,
        epgChave.isAcceptableOrUnknown(data['epg_chave']!, _epgChaveMeta),
      );
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    }
    if (data.containsKey('user_agent')) {
      context.handle(
        _userAgentMeta,
        userAgent.isAcceptableOrUnknown(data['user_agent']!, _userAgentMeta),
      );
    }
    if (data.containsKey('referrer')) {
      context.handle(
        _referrerMeta,
        referrer.isAcceptableOrUnknown(data['referrer']!, _referrerMeta),
      );
    }
    if (data.containsKey('catchup')) {
      context.handle(
        _catchupMeta,
        catchup.isAcceptableOrUnknown(data['catchup']!, _catchupMeta),
      );
    }
    if (data.containsKey('ordem')) {
      context.handle(
        _ordemMeta,
        ordem.isAcceptableOrUnknown(data['ordem']!, _ordemMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CanalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CanalRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      extId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext_id'],
      )!,
      nome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome'],
      )!,
      nomeNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome_norm'],
      )!,
      numero: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}numero'],
      ),
      logo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}logo'],
      ),
      categoriaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categoria_id'],
      )!,
      epgId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}epg_id'],
      ),
      epgChave: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}epg_chave'],
      ),
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      ),
      userAgent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_agent'],
      ),
      referrer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}referrer'],
      ),
      catchup: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catchup'],
      ),
      ordem: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordem'],
      )!,
    );
  }

  @override
  $CanaisTable createAlias(String alias) {
    return $CanaisTable(attachedDatabase, alias);
  }
}

class CanalRow extends DataClass implements Insertable<CanalRow> {
  final int id;
  final String listaId;
  final String extId;
  final String nome;
  final String nomeNorm;
  final int? numero;
  final String? logo;
  final String categoriaId;
  final String? epgId;

  /// Chave usada para achar a programação (epgId ou ligação pelo nome).
  final String? epgChave;
  final String? url;
  final String? userAgent;
  final String? referrer;
  final String? catchup;
  final int ordem;
  const CanalRow({
    required this.id,
    required this.listaId,
    required this.extId,
    required this.nome,
    required this.nomeNorm,
    this.numero,
    this.logo,
    required this.categoriaId,
    this.epgId,
    this.epgChave,
    this.url,
    this.userAgent,
    this.referrer,
    this.catchup,
    required this.ordem,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['lista_id'] = Variable<String>(listaId);
    map['ext_id'] = Variable<String>(extId);
    map['nome'] = Variable<String>(nome);
    map['nome_norm'] = Variable<String>(nomeNorm);
    if (!nullToAbsent || numero != null) {
      map['numero'] = Variable<int>(numero);
    }
    if (!nullToAbsent || logo != null) {
      map['logo'] = Variable<String>(logo);
    }
    map['categoria_id'] = Variable<String>(categoriaId);
    if (!nullToAbsent || epgId != null) {
      map['epg_id'] = Variable<String>(epgId);
    }
    if (!nullToAbsent || epgChave != null) {
      map['epg_chave'] = Variable<String>(epgChave);
    }
    if (!nullToAbsent || url != null) {
      map['url'] = Variable<String>(url);
    }
    if (!nullToAbsent || userAgent != null) {
      map['user_agent'] = Variable<String>(userAgent);
    }
    if (!nullToAbsent || referrer != null) {
      map['referrer'] = Variable<String>(referrer);
    }
    if (!nullToAbsent || catchup != null) {
      map['catchup'] = Variable<String>(catchup);
    }
    map['ordem'] = Variable<int>(ordem);
    return map;
  }

  CanaisCompanion toCompanion(bool nullToAbsent) {
    return CanaisCompanion(
      id: Value(id),
      listaId: Value(listaId),
      extId: Value(extId),
      nome: Value(nome),
      nomeNorm: Value(nomeNorm),
      numero: numero == null && nullToAbsent
          ? const Value.absent()
          : Value(numero),
      logo: logo == null && nullToAbsent ? const Value.absent() : Value(logo),
      categoriaId: Value(categoriaId),
      epgId: epgId == null && nullToAbsent
          ? const Value.absent()
          : Value(epgId),
      epgChave: epgChave == null && nullToAbsent
          ? const Value.absent()
          : Value(epgChave),
      url: url == null && nullToAbsent ? const Value.absent() : Value(url),
      userAgent: userAgent == null && nullToAbsent
          ? const Value.absent()
          : Value(userAgent),
      referrer: referrer == null && nullToAbsent
          ? const Value.absent()
          : Value(referrer),
      catchup: catchup == null && nullToAbsent
          ? const Value.absent()
          : Value(catchup),
      ordem: Value(ordem),
    );
  }

  factory CanalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CanalRow(
      id: serializer.fromJson<int>(json['id']),
      listaId: serializer.fromJson<String>(json['listaId']),
      extId: serializer.fromJson<String>(json['extId']),
      nome: serializer.fromJson<String>(json['nome']),
      nomeNorm: serializer.fromJson<String>(json['nomeNorm']),
      numero: serializer.fromJson<int?>(json['numero']),
      logo: serializer.fromJson<String?>(json['logo']),
      categoriaId: serializer.fromJson<String>(json['categoriaId']),
      epgId: serializer.fromJson<String?>(json['epgId']),
      epgChave: serializer.fromJson<String?>(json['epgChave']),
      url: serializer.fromJson<String?>(json['url']),
      userAgent: serializer.fromJson<String?>(json['userAgent']),
      referrer: serializer.fromJson<String?>(json['referrer']),
      catchup: serializer.fromJson<String?>(json['catchup']),
      ordem: serializer.fromJson<int>(json['ordem']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'listaId': serializer.toJson<String>(listaId),
      'extId': serializer.toJson<String>(extId),
      'nome': serializer.toJson<String>(nome),
      'nomeNorm': serializer.toJson<String>(nomeNorm),
      'numero': serializer.toJson<int?>(numero),
      'logo': serializer.toJson<String?>(logo),
      'categoriaId': serializer.toJson<String>(categoriaId),
      'epgId': serializer.toJson<String?>(epgId),
      'epgChave': serializer.toJson<String?>(epgChave),
      'url': serializer.toJson<String?>(url),
      'userAgent': serializer.toJson<String?>(userAgent),
      'referrer': serializer.toJson<String?>(referrer),
      'catchup': serializer.toJson<String?>(catchup),
      'ordem': serializer.toJson<int>(ordem),
    };
  }

  CanalRow copyWith({
    int? id,
    String? listaId,
    String? extId,
    String? nome,
    String? nomeNorm,
    Value<int?> numero = const Value.absent(),
    Value<String?> logo = const Value.absent(),
    String? categoriaId,
    Value<String?> epgId = const Value.absent(),
    Value<String?> epgChave = const Value.absent(),
    Value<String?> url = const Value.absent(),
    Value<String?> userAgent = const Value.absent(),
    Value<String?> referrer = const Value.absent(),
    Value<String?> catchup = const Value.absent(),
    int? ordem,
  }) => CanalRow(
    id: id ?? this.id,
    listaId: listaId ?? this.listaId,
    extId: extId ?? this.extId,
    nome: nome ?? this.nome,
    nomeNorm: nomeNorm ?? this.nomeNorm,
    numero: numero.present ? numero.value : this.numero,
    logo: logo.present ? logo.value : this.logo,
    categoriaId: categoriaId ?? this.categoriaId,
    epgId: epgId.present ? epgId.value : this.epgId,
    epgChave: epgChave.present ? epgChave.value : this.epgChave,
    url: url.present ? url.value : this.url,
    userAgent: userAgent.present ? userAgent.value : this.userAgent,
    referrer: referrer.present ? referrer.value : this.referrer,
    catchup: catchup.present ? catchup.value : this.catchup,
    ordem: ordem ?? this.ordem,
  );
  CanalRow copyWithCompanion(CanaisCompanion data) {
    return CanalRow(
      id: data.id.present ? data.id.value : this.id,
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      extId: data.extId.present ? data.extId.value : this.extId,
      nome: data.nome.present ? data.nome.value : this.nome,
      nomeNorm: data.nomeNorm.present ? data.nomeNorm.value : this.nomeNorm,
      numero: data.numero.present ? data.numero.value : this.numero,
      logo: data.logo.present ? data.logo.value : this.logo,
      categoriaId: data.categoriaId.present
          ? data.categoriaId.value
          : this.categoriaId,
      epgId: data.epgId.present ? data.epgId.value : this.epgId,
      epgChave: data.epgChave.present ? data.epgChave.value : this.epgChave,
      url: data.url.present ? data.url.value : this.url,
      userAgent: data.userAgent.present ? data.userAgent.value : this.userAgent,
      referrer: data.referrer.present ? data.referrer.value : this.referrer,
      catchup: data.catchup.present ? data.catchup.value : this.catchup,
      ordem: data.ordem.present ? data.ordem.value : this.ordem,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CanalRow(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('nomeNorm: $nomeNorm, ')
          ..write('numero: $numero, ')
          ..write('logo: $logo, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('epgId: $epgId, ')
          ..write('epgChave: $epgChave, ')
          ..write('url: $url, ')
          ..write('userAgent: $userAgent, ')
          ..write('referrer: $referrer, ')
          ..write('catchup: $catchup, ')
          ..write('ordem: $ordem')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    listaId,
    extId,
    nome,
    nomeNorm,
    numero,
    logo,
    categoriaId,
    epgId,
    epgChave,
    url,
    userAgent,
    referrer,
    catchup,
    ordem,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CanalRow &&
          other.id == this.id &&
          other.listaId == this.listaId &&
          other.extId == this.extId &&
          other.nome == this.nome &&
          other.nomeNorm == this.nomeNorm &&
          other.numero == this.numero &&
          other.logo == this.logo &&
          other.categoriaId == this.categoriaId &&
          other.epgId == this.epgId &&
          other.epgChave == this.epgChave &&
          other.url == this.url &&
          other.userAgent == this.userAgent &&
          other.referrer == this.referrer &&
          other.catchup == this.catchup &&
          other.ordem == this.ordem);
}

class CanaisCompanion extends UpdateCompanion<CanalRow> {
  final Value<int> id;
  final Value<String> listaId;
  final Value<String> extId;
  final Value<String> nome;
  final Value<String> nomeNorm;
  final Value<int?> numero;
  final Value<String?> logo;
  final Value<String> categoriaId;
  final Value<String?> epgId;
  final Value<String?> epgChave;
  final Value<String?> url;
  final Value<String?> userAgent;
  final Value<String?> referrer;
  final Value<String?> catchup;
  final Value<int> ordem;
  const CanaisCompanion({
    this.id = const Value.absent(),
    this.listaId = const Value.absent(),
    this.extId = const Value.absent(),
    this.nome = const Value.absent(),
    this.nomeNorm = const Value.absent(),
    this.numero = const Value.absent(),
    this.logo = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.epgId = const Value.absent(),
    this.epgChave = const Value.absent(),
    this.url = const Value.absent(),
    this.userAgent = const Value.absent(),
    this.referrer = const Value.absent(),
    this.catchup = const Value.absent(),
    this.ordem = const Value.absent(),
  });
  CanaisCompanion.insert({
    this.id = const Value.absent(),
    required String listaId,
    required String extId,
    required String nome,
    required String nomeNorm,
    this.numero = const Value.absent(),
    this.logo = const Value.absent(),
    required String categoriaId,
    this.epgId = const Value.absent(),
    this.epgChave = const Value.absent(),
    this.url = const Value.absent(),
    this.userAgent = const Value.absent(),
    this.referrer = const Value.absent(),
    this.catchup = const Value.absent(),
    this.ordem = const Value.absent(),
  }) : listaId = Value(listaId),
       extId = Value(extId),
       nome = Value(nome),
       nomeNorm = Value(nomeNorm),
       categoriaId = Value(categoriaId);
  static Insertable<CanalRow> custom({
    Expression<int>? id,
    Expression<String>? listaId,
    Expression<String>? extId,
    Expression<String>? nome,
    Expression<String>? nomeNorm,
    Expression<int>? numero,
    Expression<String>? logo,
    Expression<String>? categoriaId,
    Expression<String>? epgId,
    Expression<String>? epgChave,
    Expression<String>? url,
    Expression<String>? userAgent,
    Expression<String>? referrer,
    Expression<String>? catchup,
    Expression<int>? ordem,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (listaId != null) 'lista_id': listaId,
      if (extId != null) 'ext_id': extId,
      if (nome != null) 'nome': nome,
      if (nomeNorm != null) 'nome_norm': nomeNorm,
      if (numero != null) 'numero': numero,
      if (logo != null) 'logo': logo,
      if (categoriaId != null) 'categoria_id': categoriaId,
      if (epgId != null) 'epg_id': epgId,
      if (epgChave != null) 'epg_chave': epgChave,
      if (url != null) 'url': url,
      if (userAgent != null) 'user_agent': userAgent,
      if (referrer != null) 'referrer': referrer,
      if (catchup != null) 'catchup': catchup,
      if (ordem != null) 'ordem': ordem,
    });
  }

  CanaisCompanion copyWith({
    Value<int>? id,
    Value<String>? listaId,
    Value<String>? extId,
    Value<String>? nome,
    Value<String>? nomeNorm,
    Value<int?>? numero,
    Value<String?>? logo,
    Value<String>? categoriaId,
    Value<String?>? epgId,
    Value<String?>? epgChave,
    Value<String?>? url,
    Value<String?>? userAgent,
    Value<String?>? referrer,
    Value<String?>? catchup,
    Value<int>? ordem,
  }) {
    return CanaisCompanion(
      id: id ?? this.id,
      listaId: listaId ?? this.listaId,
      extId: extId ?? this.extId,
      nome: nome ?? this.nome,
      nomeNorm: nomeNorm ?? this.nomeNorm,
      numero: numero ?? this.numero,
      logo: logo ?? this.logo,
      categoriaId: categoriaId ?? this.categoriaId,
      epgId: epgId ?? this.epgId,
      epgChave: epgChave ?? this.epgChave,
      url: url ?? this.url,
      userAgent: userAgent ?? this.userAgent,
      referrer: referrer ?? this.referrer,
      catchup: catchup ?? this.catchup,
      ordem: ordem ?? this.ordem,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (extId.present) {
      map['ext_id'] = Variable<String>(extId.value);
    }
    if (nome.present) {
      map['nome'] = Variable<String>(nome.value);
    }
    if (nomeNorm.present) {
      map['nome_norm'] = Variable<String>(nomeNorm.value);
    }
    if (numero.present) {
      map['numero'] = Variable<int>(numero.value);
    }
    if (logo.present) {
      map['logo'] = Variable<String>(logo.value);
    }
    if (categoriaId.present) {
      map['categoria_id'] = Variable<String>(categoriaId.value);
    }
    if (epgId.present) {
      map['epg_id'] = Variable<String>(epgId.value);
    }
    if (epgChave.present) {
      map['epg_chave'] = Variable<String>(epgChave.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (userAgent.present) {
      map['user_agent'] = Variable<String>(userAgent.value);
    }
    if (referrer.present) {
      map['referrer'] = Variable<String>(referrer.value);
    }
    if (catchup.present) {
      map['catchup'] = Variable<String>(catchup.value);
    }
    if (ordem.present) {
      map['ordem'] = Variable<int>(ordem.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CanaisCompanion(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('nomeNorm: $nomeNorm, ')
          ..write('numero: $numero, ')
          ..write('logo: $logo, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('epgId: $epgId, ')
          ..write('epgChave: $epgChave, ')
          ..write('url: $url, ')
          ..write('userAgent: $userAgent, ')
          ..write('referrer: $referrer, ')
          ..write('catchup: $catchup, ')
          ..write('ordem: $ordem')
          ..write(')'))
        .toString();
  }
}

class $FilmesTable extends Filmes with TableInfo<$FilmesTable, FilmeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FilmesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extIdMeta = const VerificationMeta('extId');
  @override
  late final GeneratedColumn<String> extId = GeneratedColumn<String>(
    'ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeMeta = const VerificationMeta('nome');
  @override
  late final GeneratedColumn<String> nome = GeneratedColumn<String>(
    'nome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeNormMeta = const VerificationMeta(
    'nomeNorm',
  );
  @override
  late final GeneratedColumn<String> nomeNorm = GeneratedColumn<String>(
    'nome_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _capaMeta = const VerificationMeta('capa');
  @override
  late final GeneratedColumn<String> capa = GeneratedColumn<String>(
    'capa',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoriaIdMeta = const VerificationMeta(
    'categoriaId',
  );
  @override
  late final GeneratedColumn<String> categoriaId = GeneratedColumn<String>(
    'categoria_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notaMeta = const VerificationMeta('nota');
  @override
  late final GeneratedColumn<double> nota = GeneratedColumn<double>(
    'nota',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _anoMeta = const VerificationMeta('ano');
  @override
  late final GeneratedColumn<int> ano = GeneratedColumn<int>(
    'ano',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _extensaoMeta = const VerificationMeta(
    'extensao',
  );
  @override
  late final GeneratedColumn<String> extensao = GeneratedColumn<String>(
    'extensao',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _adicionadoEmMeta = const VerificationMeta(
    'adicionadoEm',
  );
  @override
  late final GeneratedColumn<int> adicionadoEm = GeneratedColumn<int>(
    'adicionado_em',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ordemMeta = const VerificationMeta('ordem');
  @override
  late final GeneratedColumn<int> ordem = GeneratedColumn<int>(
    'ordem',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    listaId,
    extId,
    nome,
    nomeNorm,
    capa,
    categoriaId,
    nota,
    ano,
    extensao,
    url,
    adicionadoEm,
    ordem,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'filmes';
  @override
  VerificationContext validateIntegrity(
    Insertable<FilmeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('ext_id')) {
      context.handle(
        _extIdMeta,
        extId.isAcceptableOrUnknown(data['ext_id']!, _extIdMeta),
      );
    } else if (isInserting) {
      context.missing(_extIdMeta);
    }
    if (data.containsKey('nome')) {
      context.handle(
        _nomeMeta,
        nome.isAcceptableOrUnknown(data['nome']!, _nomeMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeMeta);
    }
    if (data.containsKey('nome_norm')) {
      context.handle(
        _nomeNormMeta,
        nomeNorm.isAcceptableOrUnknown(data['nome_norm']!, _nomeNormMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeNormMeta);
    }
    if (data.containsKey('capa')) {
      context.handle(
        _capaMeta,
        capa.isAcceptableOrUnknown(data['capa']!, _capaMeta),
      );
    }
    if (data.containsKey('categoria_id')) {
      context.handle(
        _categoriaIdMeta,
        categoriaId.isAcceptableOrUnknown(
          data['categoria_id']!,
          _categoriaIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_categoriaIdMeta);
    }
    if (data.containsKey('nota')) {
      context.handle(
        _notaMeta,
        nota.isAcceptableOrUnknown(data['nota']!, _notaMeta),
      );
    }
    if (data.containsKey('ano')) {
      context.handle(
        _anoMeta,
        ano.isAcceptableOrUnknown(data['ano']!, _anoMeta),
      );
    }
    if (data.containsKey('extensao')) {
      context.handle(
        _extensaoMeta,
        extensao.isAcceptableOrUnknown(data['extensao']!, _extensaoMeta),
      );
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    }
    if (data.containsKey('adicionado_em')) {
      context.handle(
        _adicionadoEmMeta,
        adicionadoEm.isAcceptableOrUnknown(
          data['adicionado_em']!,
          _adicionadoEmMeta,
        ),
      );
    }
    if (data.containsKey('ordem')) {
      context.handle(
        _ordemMeta,
        ordem.isAcceptableOrUnknown(data['ordem']!, _ordemMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FilmeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FilmeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      extId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext_id'],
      )!,
      nome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome'],
      )!,
      nomeNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome_norm'],
      )!,
      capa: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}capa'],
      ),
      categoriaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categoria_id'],
      )!,
      nota: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}nota'],
      ),
      ano: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ano'],
      ),
      extensao: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extensao'],
      ),
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      ),
      adicionadoEm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}adicionado_em'],
      ),
      ordem: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordem'],
      )!,
    );
  }

  @override
  $FilmesTable createAlias(String alias) {
    return $FilmesTable(attachedDatabase, alias);
  }
}

class FilmeRow extends DataClass implements Insertable<FilmeRow> {
  final int id;
  final String listaId;
  final String extId;
  final String nome;
  final String nomeNorm;
  final String? capa;
  final String categoriaId;
  final double? nota;
  final int? ano;
  final String? extensao;
  final String? url;
  final int? adicionadoEm;
  final int ordem;
  const FilmeRow({
    required this.id,
    required this.listaId,
    required this.extId,
    required this.nome,
    required this.nomeNorm,
    this.capa,
    required this.categoriaId,
    this.nota,
    this.ano,
    this.extensao,
    this.url,
    this.adicionadoEm,
    required this.ordem,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['lista_id'] = Variable<String>(listaId);
    map['ext_id'] = Variable<String>(extId);
    map['nome'] = Variable<String>(nome);
    map['nome_norm'] = Variable<String>(nomeNorm);
    if (!nullToAbsent || capa != null) {
      map['capa'] = Variable<String>(capa);
    }
    map['categoria_id'] = Variable<String>(categoriaId);
    if (!nullToAbsent || nota != null) {
      map['nota'] = Variable<double>(nota);
    }
    if (!nullToAbsent || ano != null) {
      map['ano'] = Variable<int>(ano);
    }
    if (!nullToAbsent || extensao != null) {
      map['extensao'] = Variable<String>(extensao);
    }
    if (!nullToAbsent || url != null) {
      map['url'] = Variable<String>(url);
    }
    if (!nullToAbsent || adicionadoEm != null) {
      map['adicionado_em'] = Variable<int>(adicionadoEm);
    }
    map['ordem'] = Variable<int>(ordem);
    return map;
  }

  FilmesCompanion toCompanion(bool nullToAbsent) {
    return FilmesCompanion(
      id: Value(id),
      listaId: Value(listaId),
      extId: Value(extId),
      nome: Value(nome),
      nomeNorm: Value(nomeNorm),
      capa: capa == null && nullToAbsent ? const Value.absent() : Value(capa),
      categoriaId: Value(categoriaId),
      nota: nota == null && nullToAbsent ? const Value.absent() : Value(nota),
      ano: ano == null && nullToAbsent ? const Value.absent() : Value(ano),
      extensao: extensao == null && nullToAbsent
          ? const Value.absent()
          : Value(extensao),
      url: url == null && nullToAbsent ? const Value.absent() : Value(url),
      adicionadoEm: adicionadoEm == null && nullToAbsent
          ? const Value.absent()
          : Value(adicionadoEm),
      ordem: Value(ordem),
    );
  }

  factory FilmeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FilmeRow(
      id: serializer.fromJson<int>(json['id']),
      listaId: serializer.fromJson<String>(json['listaId']),
      extId: serializer.fromJson<String>(json['extId']),
      nome: serializer.fromJson<String>(json['nome']),
      nomeNorm: serializer.fromJson<String>(json['nomeNorm']),
      capa: serializer.fromJson<String?>(json['capa']),
      categoriaId: serializer.fromJson<String>(json['categoriaId']),
      nota: serializer.fromJson<double?>(json['nota']),
      ano: serializer.fromJson<int?>(json['ano']),
      extensao: serializer.fromJson<String?>(json['extensao']),
      url: serializer.fromJson<String?>(json['url']),
      adicionadoEm: serializer.fromJson<int?>(json['adicionadoEm']),
      ordem: serializer.fromJson<int>(json['ordem']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'listaId': serializer.toJson<String>(listaId),
      'extId': serializer.toJson<String>(extId),
      'nome': serializer.toJson<String>(nome),
      'nomeNorm': serializer.toJson<String>(nomeNorm),
      'capa': serializer.toJson<String?>(capa),
      'categoriaId': serializer.toJson<String>(categoriaId),
      'nota': serializer.toJson<double?>(nota),
      'ano': serializer.toJson<int?>(ano),
      'extensao': serializer.toJson<String?>(extensao),
      'url': serializer.toJson<String?>(url),
      'adicionadoEm': serializer.toJson<int?>(adicionadoEm),
      'ordem': serializer.toJson<int>(ordem),
    };
  }

  FilmeRow copyWith({
    int? id,
    String? listaId,
    String? extId,
    String? nome,
    String? nomeNorm,
    Value<String?> capa = const Value.absent(),
    String? categoriaId,
    Value<double?> nota = const Value.absent(),
    Value<int?> ano = const Value.absent(),
    Value<String?> extensao = const Value.absent(),
    Value<String?> url = const Value.absent(),
    Value<int?> adicionadoEm = const Value.absent(),
    int? ordem,
  }) => FilmeRow(
    id: id ?? this.id,
    listaId: listaId ?? this.listaId,
    extId: extId ?? this.extId,
    nome: nome ?? this.nome,
    nomeNorm: nomeNorm ?? this.nomeNorm,
    capa: capa.present ? capa.value : this.capa,
    categoriaId: categoriaId ?? this.categoriaId,
    nota: nota.present ? nota.value : this.nota,
    ano: ano.present ? ano.value : this.ano,
    extensao: extensao.present ? extensao.value : this.extensao,
    url: url.present ? url.value : this.url,
    adicionadoEm: adicionadoEm.present ? adicionadoEm.value : this.adicionadoEm,
    ordem: ordem ?? this.ordem,
  );
  FilmeRow copyWithCompanion(FilmesCompanion data) {
    return FilmeRow(
      id: data.id.present ? data.id.value : this.id,
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      extId: data.extId.present ? data.extId.value : this.extId,
      nome: data.nome.present ? data.nome.value : this.nome,
      nomeNorm: data.nomeNorm.present ? data.nomeNorm.value : this.nomeNorm,
      capa: data.capa.present ? data.capa.value : this.capa,
      categoriaId: data.categoriaId.present
          ? data.categoriaId.value
          : this.categoriaId,
      nota: data.nota.present ? data.nota.value : this.nota,
      ano: data.ano.present ? data.ano.value : this.ano,
      extensao: data.extensao.present ? data.extensao.value : this.extensao,
      url: data.url.present ? data.url.value : this.url,
      adicionadoEm: data.adicionadoEm.present
          ? data.adicionadoEm.value
          : this.adicionadoEm,
      ordem: data.ordem.present ? data.ordem.value : this.ordem,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FilmeRow(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('nomeNorm: $nomeNorm, ')
          ..write('capa: $capa, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('nota: $nota, ')
          ..write('ano: $ano, ')
          ..write('extensao: $extensao, ')
          ..write('url: $url, ')
          ..write('adicionadoEm: $adicionadoEm, ')
          ..write('ordem: $ordem')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    listaId,
    extId,
    nome,
    nomeNorm,
    capa,
    categoriaId,
    nota,
    ano,
    extensao,
    url,
    adicionadoEm,
    ordem,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FilmeRow &&
          other.id == this.id &&
          other.listaId == this.listaId &&
          other.extId == this.extId &&
          other.nome == this.nome &&
          other.nomeNorm == this.nomeNorm &&
          other.capa == this.capa &&
          other.categoriaId == this.categoriaId &&
          other.nota == this.nota &&
          other.ano == this.ano &&
          other.extensao == this.extensao &&
          other.url == this.url &&
          other.adicionadoEm == this.adicionadoEm &&
          other.ordem == this.ordem);
}

class FilmesCompanion extends UpdateCompanion<FilmeRow> {
  final Value<int> id;
  final Value<String> listaId;
  final Value<String> extId;
  final Value<String> nome;
  final Value<String> nomeNorm;
  final Value<String?> capa;
  final Value<String> categoriaId;
  final Value<double?> nota;
  final Value<int?> ano;
  final Value<String?> extensao;
  final Value<String?> url;
  final Value<int?> adicionadoEm;
  final Value<int> ordem;
  const FilmesCompanion({
    this.id = const Value.absent(),
    this.listaId = const Value.absent(),
    this.extId = const Value.absent(),
    this.nome = const Value.absent(),
    this.nomeNorm = const Value.absent(),
    this.capa = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.nota = const Value.absent(),
    this.ano = const Value.absent(),
    this.extensao = const Value.absent(),
    this.url = const Value.absent(),
    this.adicionadoEm = const Value.absent(),
    this.ordem = const Value.absent(),
  });
  FilmesCompanion.insert({
    this.id = const Value.absent(),
    required String listaId,
    required String extId,
    required String nome,
    required String nomeNorm,
    this.capa = const Value.absent(),
    required String categoriaId,
    this.nota = const Value.absent(),
    this.ano = const Value.absent(),
    this.extensao = const Value.absent(),
    this.url = const Value.absent(),
    this.adicionadoEm = const Value.absent(),
    this.ordem = const Value.absent(),
  }) : listaId = Value(listaId),
       extId = Value(extId),
       nome = Value(nome),
       nomeNorm = Value(nomeNorm),
       categoriaId = Value(categoriaId);
  static Insertable<FilmeRow> custom({
    Expression<int>? id,
    Expression<String>? listaId,
    Expression<String>? extId,
    Expression<String>? nome,
    Expression<String>? nomeNorm,
    Expression<String>? capa,
    Expression<String>? categoriaId,
    Expression<double>? nota,
    Expression<int>? ano,
    Expression<String>? extensao,
    Expression<String>? url,
    Expression<int>? adicionadoEm,
    Expression<int>? ordem,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (listaId != null) 'lista_id': listaId,
      if (extId != null) 'ext_id': extId,
      if (nome != null) 'nome': nome,
      if (nomeNorm != null) 'nome_norm': nomeNorm,
      if (capa != null) 'capa': capa,
      if (categoriaId != null) 'categoria_id': categoriaId,
      if (nota != null) 'nota': nota,
      if (ano != null) 'ano': ano,
      if (extensao != null) 'extensao': extensao,
      if (url != null) 'url': url,
      if (adicionadoEm != null) 'adicionado_em': adicionadoEm,
      if (ordem != null) 'ordem': ordem,
    });
  }

  FilmesCompanion copyWith({
    Value<int>? id,
    Value<String>? listaId,
    Value<String>? extId,
    Value<String>? nome,
    Value<String>? nomeNorm,
    Value<String?>? capa,
    Value<String>? categoriaId,
    Value<double?>? nota,
    Value<int?>? ano,
    Value<String?>? extensao,
    Value<String?>? url,
    Value<int?>? adicionadoEm,
    Value<int>? ordem,
  }) {
    return FilmesCompanion(
      id: id ?? this.id,
      listaId: listaId ?? this.listaId,
      extId: extId ?? this.extId,
      nome: nome ?? this.nome,
      nomeNorm: nomeNorm ?? this.nomeNorm,
      capa: capa ?? this.capa,
      categoriaId: categoriaId ?? this.categoriaId,
      nota: nota ?? this.nota,
      ano: ano ?? this.ano,
      extensao: extensao ?? this.extensao,
      url: url ?? this.url,
      adicionadoEm: adicionadoEm ?? this.adicionadoEm,
      ordem: ordem ?? this.ordem,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (extId.present) {
      map['ext_id'] = Variable<String>(extId.value);
    }
    if (nome.present) {
      map['nome'] = Variable<String>(nome.value);
    }
    if (nomeNorm.present) {
      map['nome_norm'] = Variable<String>(nomeNorm.value);
    }
    if (capa.present) {
      map['capa'] = Variable<String>(capa.value);
    }
    if (categoriaId.present) {
      map['categoria_id'] = Variable<String>(categoriaId.value);
    }
    if (nota.present) {
      map['nota'] = Variable<double>(nota.value);
    }
    if (ano.present) {
      map['ano'] = Variable<int>(ano.value);
    }
    if (extensao.present) {
      map['extensao'] = Variable<String>(extensao.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (adicionadoEm.present) {
      map['adicionado_em'] = Variable<int>(adicionadoEm.value);
    }
    if (ordem.present) {
      map['ordem'] = Variable<int>(ordem.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FilmesCompanion(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('nomeNorm: $nomeNorm, ')
          ..write('capa: $capa, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('nota: $nota, ')
          ..write('ano: $ano, ')
          ..write('extensao: $extensao, ')
          ..write('url: $url, ')
          ..write('adicionadoEm: $adicionadoEm, ')
          ..write('ordem: $ordem')
          ..write(')'))
        .toString();
  }
}

class $SeriesTable extends Series with TableInfo<$SeriesTable, SerieRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extIdMeta = const VerificationMeta('extId');
  @override
  late final GeneratedColumn<String> extId = GeneratedColumn<String>(
    'ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeMeta = const VerificationMeta('nome');
  @override
  late final GeneratedColumn<String> nome = GeneratedColumn<String>(
    'nome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeNormMeta = const VerificationMeta(
    'nomeNorm',
  );
  @override
  late final GeneratedColumn<String> nomeNorm = GeneratedColumn<String>(
    'nome_norm',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _capaMeta = const VerificationMeta('capa');
  @override
  late final GeneratedColumn<String> capa = GeneratedColumn<String>(
    'capa',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoriaIdMeta = const VerificationMeta(
    'categoriaId',
  );
  @override
  late final GeneratedColumn<String> categoriaId = GeneratedColumn<String>(
    'categoria_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notaMeta = const VerificationMeta('nota');
  @override
  late final GeneratedColumn<double> nota = GeneratedColumn<double>(
    'nota',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _anoMeta = const VerificationMeta('ano');
  @override
  late final GeneratedColumn<int> ano = GeneratedColumn<int>(
    'ano',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sinopseMeta = const VerificationMeta(
    'sinopse',
  );
  @override
  late final GeneratedColumn<String> sinopse = GeneratedColumn<String>(
    'sinopse',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _adicionadoEmMeta = const VerificationMeta(
    'adicionadoEm',
  );
  @override
  late final GeneratedColumn<int> adicionadoEm = GeneratedColumn<int>(
    'adicionado_em',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ordemMeta = const VerificationMeta('ordem');
  @override
  late final GeneratedColumn<int> ordem = GeneratedColumn<int>(
    'ordem',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    listaId,
    extId,
    nome,
    nomeNorm,
    capa,
    categoriaId,
    nota,
    ano,
    sinopse,
    adicionadoEm,
    ordem,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'series';
  @override
  VerificationContext validateIntegrity(
    Insertable<SerieRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('ext_id')) {
      context.handle(
        _extIdMeta,
        extId.isAcceptableOrUnknown(data['ext_id']!, _extIdMeta),
      );
    } else if (isInserting) {
      context.missing(_extIdMeta);
    }
    if (data.containsKey('nome')) {
      context.handle(
        _nomeMeta,
        nome.isAcceptableOrUnknown(data['nome']!, _nomeMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeMeta);
    }
    if (data.containsKey('nome_norm')) {
      context.handle(
        _nomeNormMeta,
        nomeNorm.isAcceptableOrUnknown(data['nome_norm']!, _nomeNormMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeNormMeta);
    }
    if (data.containsKey('capa')) {
      context.handle(
        _capaMeta,
        capa.isAcceptableOrUnknown(data['capa']!, _capaMeta),
      );
    }
    if (data.containsKey('categoria_id')) {
      context.handle(
        _categoriaIdMeta,
        categoriaId.isAcceptableOrUnknown(
          data['categoria_id']!,
          _categoriaIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_categoriaIdMeta);
    }
    if (data.containsKey('nota')) {
      context.handle(
        _notaMeta,
        nota.isAcceptableOrUnknown(data['nota']!, _notaMeta),
      );
    }
    if (data.containsKey('ano')) {
      context.handle(
        _anoMeta,
        ano.isAcceptableOrUnknown(data['ano']!, _anoMeta),
      );
    }
    if (data.containsKey('sinopse')) {
      context.handle(
        _sinopseMeta,
        sinopse.isAcceptableOrUnknown(data['sinopse']!, _sinopseMeta),
      );
    }
    if (data.containsKey('adicionado_em')) {
      context.handle(
        _adicionadoEmMeta,
        adicionadoEm.isAcceptableOrUnknown(
          data['adicionado_em']!,
          _adicionadoEmMeta,
        ),
      );
    }
    if (data.containsKey('ordem')) {
      context.handle(
        _ordemMeta,
        ordem.isAcceptableOrUnknown(data['ordem']!, _ordemMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SerieRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SerieRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      extId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext_id'],
      )!,
      nome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome'],
      )!,
      nomeNorm: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome_norm'],
      )!,
      capa: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}capa'],
      ),
      categoriaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categoria_id'],
      )!,
      nota: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}nota'],
      ),
      ano: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ano'],
      ),
      sinopse: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sinopse'],
      ),
      adicionadoEm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}adicionado_em'],
      ),
      ordem: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordem'],
      )!,
    );
  }

  @override
  $SeriesTable createAlias(String alias) {
    return $SeriesTable(attachedDatabase, alias);
  }
}

class SerieRow extends DataClass implements Insertable<SerieRow> {
  final int id;
  final String listaId;
  final String extId;
  final String nome;
  final String nomeNorm;
  final String? capa;
  final String categoriaId;
  final double? nota;
  final int? ano;
  final String? sinopse;
  final int? adicionadoEm;
  final int ordem;
  const SerieRow({
    required this.id,
    required this.listaId,
    required this.extId,
    required this.nome,
    required this.nomeNorm,
    this.capa,
    required this.categoriaId,
    this.nota,
    this.ano,
    this.sinopse,
    this.adicionadoEm,
    required this.ordem,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['lista_id'] = Variable<String>(listaId);
    map['ext_id'] = Variable<String>(extId);
    map['nome'] = Variable<String>(nome);
    map['nome_norm'] = Variable<String>(nomeNorm);
    if (!nullToAbsent || capa != null) {
      map['capa'] = Variable<String>(capa);
    }
    map['categoria_id'] = Variable<String>(categoriaId);
    if (!nullToAbsent || nota != null) {
      map['nota'] = Variable<double>(nota);
    }
    if (!nullToAbsent || ano != null) {
      map['ano'] = Variable<int>(ano);
    }
    if (!nullToAbsent || sinopse != null) {
      map['sinopse'] = Variable<String>(sinopse);
    }
    if (!nullToAbsent || adicionadoEm != null) {
      map['adicionado_em'] = Variable<int>(adicionadoEm);
    }
    map['ordem'] = Variable<int>(ordem);
    return map;
  }

  SeriesCompanion toCompanion(bool nullToAbsent) {
    return SeriesCompanion(
      id: Value(id),
      listaId: Value(listaId),
      extId: Value(extId),
      nome: Value(nome),
      nomeNorm: Value(nomeNorm),
      capa: capa == null && nullToAbsent ? const Value.absent() : Value(capa),
      categoriaId: Value(categoriaId),
      nota: nota == null && nullToAbsent ? const Value.absent() : Value(nota),
      ano: ano == null && nullToAbsent ? const Value.absent() : Value(ano),
      sinopse: sinopse == null && nullToAbsent
          ? const Value.absent()
          : Value(sinopse),
      adicionadoEm: adicionadoEm == null && nullToAbsent
          ? const Value.absent()
          : Value(adicionadoEm),
      ordem: Value(ordem),
    );
  }

  factory SerieRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SerieRow(
      id: serializer.fromJson<int>(json['id']),
      listaId: serializer.fromJson<String>(json['listaId']),
      extId: serializer.fromJson<String>(json['extId']),
      nome: serializer.fromJson<String>(json['nome']),
      nomeNorm: serializer.fromJson<String>(json['nomeNorm']),
      capa: serializer.fromJson<String?>(json['capa']),
      categoriaId: serializer.fromJson<String>(json['categoriaId']),
      nota: serializer.fromJson<double?>(json['nota']),
      ano: serializer.fromJson<int?>(json['ano']),
      sinopse: serializer.fromJson<String?>(json['sinopse']),
      adicionadoEm: serializer.fromJson<int?>(json['adicionadoEm']),
      ordem: serializer.fromJson<int>(json['ordem']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'listaId': serializer.toJson<String>(listaId),
      'extId': serializer.toJson<String>(extId),
      'nome': serializer.toJson<String>(nome),
      'nomeNorm': serializer.toJson<String>(nomeNorm),
      'capa': serializer.toJson<String?>(capa),
      'categoriaId': serializer.toJson<String>(categoriaId),
      'nota': serializer.toJson<double?>(nota),
      'ano': serializer.toJson<int?>(ano),
      'sinopse': serializer.toJson<String?>(sinopse),
      'adicionadoEm': serializer.toJson<int?>(adicionadoEm),
      'ordem': serializer.toJson<int>(ordem),
    };
  }

  SerieRow copyWith({
    int? id,
    String? listaId,
    String? extId,
    String? nome,
    String? nomeNorm,
    Value<String?> capa = const Value.absent(),
    String? categoriaId,
    Value<double?> nota = const Value.absent(),
    Value<int?> ano = const Value.absent(),
    Value<String?> sinopse = const Value.absent(),
    Value<int?> adicionadoEm = const Value.absent(),
    int? ordem,
  }) => SerieRow(
    id: id ?? this.id,
    listaId: listaId ?? this.listaId,
    extId: extId ?? this.extId,
    nome: nome ?? this.nome,
    nomeNorm: nomeNorm ?? this.nomeNorm,
    capa: capa.present ? capa.value : this.capa,
    categoriaId: categoriaId ?? this.categoriaId,
    nota: nota.present ? nota.value : this.nota,
    ano: ano.present ? ano.value : this.ano,
    sinopse: sinopse.present ? sinopse.value : this.sinopse,
    adicionadoEm: adicionadoEm.present ? adicionadoEm.value : this.adicionadoEm,
    ordem: ordem ?? this.ordem,
  );
  SerieRow copyWithCompanion(SeriesCompanion data) {
    return SerieRow(
      id: data.id.present ? data.id.value : this.id,
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      extId: data.extId.present ? data.extId.value : this.extId,
      nome: data.nome.present ? data.nome.value : this.nome,
      nomeNorm: data.nomeNorm.present ? data.nomeNorm.value : this.nomeNorm,
      capa: data.capa.present ? data.capa.value : this.capa,
      categoriaId: data.categoriaId.present
          ? data.categoriaId.value
          : this.categoriaId,
      nota: data.nota.present ? data.nota.value : this.nota,
      ano: data.ano.present ? data.ano.value : this.ano,
      sinopse: data.sinopse.present ? data.sinopse.value : this.sinopse,
      adicionadoEm: data.adicionadoEm.present
          ? data.adicionadoEm.value
          : this.adicionadoEm,
      ordem: data.ordem.present ? data.ordem.value : this.ordem,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SerieRow(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('nomeNorm: $nomeNorm, ')
          ..write('capa: $capa, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('nota: $nota, ')
          ..write('ano: $ano, ')
          ..write('sinopse: $sinopse, ')
          ..write('adicionadoEm: $adicionadoEm, ')
          ..write('ordem: $ordem')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    listaId,
    extId,
    nome,
    nomeNorm,
    capa,
    categoriaId,
    nota,
    ano,
    sinopse,
    adicionadoEm,
    ordem,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SerieRow &&
          other.id == this.id &&
          other.listaId == this.listaId &&
          other.extId == this.extId &&
          other.nome == this.nome &&
          other.nomeNorm == this.nomeNorm &&
          other.capa == this.capa &&
          other.categoriaId == this.categoriaId &&
          other.nota == this.nota &&
          other.ano == this.ano &&
          other.sinopse == this.sinopse &&
          other.adicionadoEm == this.adicionadoEm &&
          other.ordem == this.ordem);
}

class SeriesCompanion extends UpdateCompanion<SerieRow> {
  final Value<int> id;
  final Value<String> listaId;
  final Value<String> extId;
  final Value<String> nome;
  final Value<String> nomeNorm;
  final Value<String?> capa;
  final Value<String> categoriaId;
  final Value<double?> nota;
  final Value<int?> ano;
  final Value<String?> sinopse;
  final Value<int?> adicionadoEm;
  final Value<int> ordem;
  const SeriesCompanion({
    this.id = const Value.absent(),
    this.listaId = const Value.absent(),
    this.extId = const Value.absent(),
    this.nome = const Value.absent(),
    this.nomeNorm = const Value.absent(),
    this.capa = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.nota = const Value.absent(),
    this.ano = const Value.absent(),
    this.sinopse = const Value.absent(),
    this.adicionadoEm = const Value.absent(),
    this.ordem = const Value.absent(),
  });
  SeriesCompanion.insert({
    this.id = const Value.absent(),
    required String listaId,
    required String extId,
    required String nome,
    required String nomeNorm,
    this.capa = const Value.absent(),
    required String categoriaId,
    this.nota = const Value.absent(),
    this.ano = const Value.absent(),
    this.sinopse = const Value.absent(),
    this.adicionadoEm = const Value.absent(),
    this.ordem = const Value.absent(),
  }) : listaId = Value(listaId),
       extId = Value(extId),
       nome = Value(nome),
       nomeNorm = Value(nomeNorm),
       categoriaId = Value(categoriaId);
  static Insertable<SerieRow> custom({
    Expression<int>? id,
    Expression<String>? listaId,
    Expression<String>? extId,
    Expression<String>? nome,
    Expression<String>? nomeNorm,
    Expression<String>? capa,
    Expression<String>? categoriaId,
    Expression<double>? nota,
    Expression<int>? ano,
    Expression<String>? sinopse,
    Expression<int>? adicionadoEm,
    Expression<int>? ordem,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (listaId != null) 'lista_id': listaId,
      if (extId != null) 'ext_id': extId,
      if (nome != null) 'nome': nome,
      if (nomeNorm != null) 'nome_norm': nomeNorm,
      if (capa != null) 'capa': capa,
      if (categoriaId != null) 'categoria_id': categoriaId,
      if (nota != null) 'nota': nota,
      if (ano != null) 'ano': ano,
      if (sinopse != null) 'sinopse': sinopse,
      if (adicionadoEm != null) 'adicionado_em': adicionadoEm,
      if (ordem != null) 'ordem': ordem,
    });
  }

  SeriesCompanion copyWith({
    Value<int>? id,
    Value<String>? listaId,
    Value<String>? extId,
    Value<String>? nome,
    Value<String>? nomeNorm,
    Value<String?>? capa,
    Value<String>? categoriaId,
    Value<double?>? nota,
    Value<int?>? ano,
    Value<String?>? sinopse,
    Value<int?>? adicionadoEm,
    Value<int>? ordem,
  }) {
    return SeriesCompanion(
      id: id ?? this.id,
      listaId: listaId ?? this.listaId,
      extId: extId ?? this.extId,
      nome: nome ?? this.nome,
      nomeNorm: nomeNorm ?? this.nomeNorm,
      capa: capa ?? this.capa,
      categoriaId: categoriaId ?? this.categoriaId,
      nota: nota ?? this.nota,
      ano: ano ?? this.ano,
      sinopse: sinopse ?? this.sinopse,
      adicionadoEm: adicionadoEm ?? this.adicionadoEm,
      ordem: ordem ?? this.ordem,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (extId.present) {
      map['ext_id'] = Variable<String>(extId.value);
    }
    if (nome.present) {
      map['nome'] = Variable<String>(nome.value);
    }
    if (nomeNorm.present) {
      map['nome_norm'] = Variable<String>(nomeNorm.value);
    }
    if (capa.present) {
      map['capa'] = Variable<String>(capa.value);
    }
    if (categoriaId.present) {
      map['categoria_id'] = Variable<String>(categoriaId.value);
    }
    if (nota.present) {
      map['nota'] = Variable<double>(nota.value);
    }
    if (ano.present) {
      map['ano'] = Variable<int>(ano.value);
    }
    if (sinopse.present) {
      map['sinopse'] = Variable<String>(sinopse.value);
    }
    if (adicionadoEm.present) {
      map['adicionado_em'] = Variable<int>(adicionadoEm.value);
    }
    if (ordem.present) {
      map['ordem'] = Variable<int>(ordem.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeriesCompanion(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('nomeNorm: $nomeNorm, ')
          ..write('capa: $capa, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('nota: $nota, ')
          ..write('ano: $ano, ')
          ..write('sinopse: $sinopse, ')
          ..write('adicionadoEm: $adicionadoEm, ')
          ..write('ordem: $ordem')
          ..write(')'))
        .toString();
  }
}

class $EpisodiosTable extends Episodios
    with TableInfo<$EpisodiosTable, EpisodioRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EpisodiosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serieExtIdMeta = const VerificationMeta(
    'serieExtId',
  );
  @override
  late final GeneratedColumn<String> serieExtId = GeneratedColumn<String>(
    'serie_ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extIdMeta = const VerificationMeta('extId');
  @override
  late final GeneratedColumn<String> extId = GeneratedColumn<String>(
    'ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _temporadaMeta = const VerificationMeta(
    'temporada',
  );
  @override
  late final GeneratedColumn<int> temporada = GeneratedColumn<int>(
    'temporada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _numeroMeta = const VerificationMeta('numero');
  @override
  late final GeneratedColumn<int> numero = GeneratedColumn<int>(
    'numero',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tituloMeta = const VerificationMeta('titulo');
  @override
  late final GeneratedColumn<String> titulo = GeneratedColumn<String>(
    'titulo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _capaMeta = const VerificationMeta('capa');
  @override
  late final GeneratedColumn<String> capa = GeneratedColumn<String>(
    'capa',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _extensaoMeta = const VerificationMeta(
    'extensao',
  );
  @override
  late final GeneratedColumn<String> extensao = GeneratedColumn<String>(
    'extensao',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _duracaoSegMeta = const VerificationMeta(
    'duracaoSeg',
  );
  @override
  late final GeneratedColumn<int> duracaoSeg = GeneratedColumn<int>(
    'duracao_seg',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    listaId,
    serieExtId,
    extId,
    temporada,
    numero,
    titulo,
    url,
    capa,
    extensao,
    duracaoSeg,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'episodios';
  @override
  VerificationContext validateIntegrity(
    Insertable<EpisodioRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('serie_ext_id')) {
      context.handle(
        _serieExtIdMeta,
        serieExtId.isAcceptableOrUnknown(
          data['serie_ext_id']!,
          _serieExtIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_serieExtIdMeta);
    }
    if (data.containsKey('ext_id')) {
      context.handle(
        _extIdMeta,
        extId.isAcceptableOrUnknown(data['ext_id']!, _extIdMeta),
      );
    } else if (isInserting) {
      context.missing(_extIdMeta);
    }
    if (data.containsKey('temporada')) {
      context.handle(
        _temporadaMeta,
        temporada.isAcceptableOrUnknown(data['temporada']!, _temporadaMeta),
      );
    } else if (isInserting) {
      context.missing(_temporadaMeta);
    }
    if (data.containsKey('numero')) {
      context.handle(
        _numeroMeta,
        numero.isAcceptableOrUnknown(data['numero']!, _numeroMeta),
      );
    } else if (isInserting) {
      context.missing(_numeroMeta);
    }
    if (data.containsKey('titulo')) {
      context.handle(
        _tituloMeta,
        titulo.isAcceptableOrUnknown(data['titulo']!, _tituloMeta),
      );
    } else if (isInserting) {
      context.missing(_tituloMeta);
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    }
    if (data.containsKey('capa')) {
      context.handle(
        _capaMeta,
        capa.isAcceptableOrUnknown(data['capa']!, _capaMeta),
      );
    }
    if (data.containsKey('extensao')) {
      context.handle(
        _extensaoMeta,
        extensao.isAcceptableOrUnknown(data['extensao']!, _extensaoMeta),
      );
    }
    if (data.containsKey('duracao_seg')) {
      context.handle(
        _duracaoSegMeta,
        duracaoSeg.isAcceptableOrUnknown(data['duracao_seg']!, _duracaoSegMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EpisodioRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EpisodioRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      serieExtId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}serie_ext_id'],
      )!,
      extId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext_id'],
      )!,
      temporada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}temporada'],
      )!,
      numero: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}numero'],
      )!,
      titulo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}titulo'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      ),
      capa: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}capa'],
      ),
      extensao: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extensao'],
      ),
      duracaoSeg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duracao_seg'],
      ),
    );
  }

  @override
  $EpisodiosTable createAlias(String alias) {
    return $EpisodiosTable(attachedDatabase, alias);
  }
}

class EpisodioRow extends DataClass implements Insertable<EpisodioRow> {
  final int id;
  final String listaId;
  final String serieExtId;
  final String extId;
  final int temporada;
  final int numero;
  final String titulo;
  final String? url;
  final String? capa;
  final String? extensao;
  final int? duracaoSeg;
  const EpisodioRow({
    required this.id,
    required this.listaId,
    required this.serieExtId,
    required this.extId,
    required this.temporada,
    required this.numero,
    required this.titulo,
    this.url,
    this.capa,
    this.extensao,
    this.duracaoSeg,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['lista_id'] = Variable<String>(listaId);
    map['serie_ext_id'] = Variable<String>(serieExtId);
    map['ext_id'] = Variable<String>(extId);
    map['temporada'] = Variable<int>(temporada);
    map['numero'] = Variable<int>(numero);
    map['titulo'] = Variable<String>(titulo);
    if (!nullToAbsent || url != null) {
      map['url'] = Variable<String>(url);
    }
    if (!nullToAbsent || capa != null) {
      map['capa'] = Variable<String>(capa);
    }
    if (!nullToAbsent || extensao != null) {
      map['extensao'] = Variable<String>(extensao);
    }
    if (!nullToAbsent || duracaoSeg != null) {
      map['duracao_seg'] = Variable<int>(duracaoSeg);
    }
    return map;
  }

  EpisodiosCompanion toCompanion(bool nullToAbsent) {
    return EpisodiosCompanion(
      id: Value(id),
      listaId: Value(listaId),
      serieExtId: Value(serieExtId),
      extId: Value(extId),
      temporada: Value(temporada),
      numero: Value(numero),
      titulo: Value(titulo),
      url: url == null && nullToAbsent ? const Value.absent() : Value(url),
      capa: capa == null && nullToAbsent ? const Value.absent() : Value(capa),
      extensao: extensao == null && nullToAbsent
          ? const Value.absent()
          : Value(extensao),
      duracaoSeg: duracaoSeg == null && nullToAbsent
          ? const Value.absent()
          : Value(duracaoSeg),
    );
  }

  factory EpisodioRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EpisodioRow(
      id: serializer.fromJson<int>(json['id']),
      listaId: serializer.fromJson<String>(json['listaId']),
      serieExtId: serializer.fromJson<String>(json['serieExtId']),
      extId: serializer.fromJson<String>(json['extId']),
      temporada: serializer.fromJson<int>(json['temporada']),
      numero: serializer.fromJson<int>(json['numero']),
      titulo: serializer.fromJson<String>(json['titulo']),
      url: serializer.fromJson<String?>(json['url']),
      capa: serializer.fromJson<String?>(json['capa']),
      extensao: serializer.fromJson<String?>(json['extensao']),
      duracaoSeg: serializer.fromJson<int?>(json['duracaoSeg']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'listaId': serializer.toJson<String>(listaId),
      'serieExtId': serializer.toJson<String>(serieExtId),
      'extId': serializer.toJson<String>(extId),
      'temporada': serializer.toJson<int>(temporada),
      'numero': serializer.toJson<int>(numero),
      'titulo': serializer.toJson<String>(titulo),
      'url': serializer.toJson<String?>(url),
      'capa': serializer.toJson<String?>(capa),
      'extensao': serializer.toJson<String?>(extensao),
      'duracaoSeg': serializer.toJson<int?>(duracaoSeg),
    };
  }

  EpisodioRow copyWith({
    int? id,
    String? listaId,
    String? serieExtId,
    String? extId,
    int? temporada,
    int? numero,
    String? titulo,
    Value<String?> url = const Value.absent(),
    Value<String?> capa = const Value.absent(),
    Value<String?> extensao = const Value.absent(),
    Value<int?> duracaoSeg = const Value.absent(),
  }) => EpisodioRow(
    id: id ?? this.id,
    listaId: listaId ?? this.listaId,
    serieExtId: serieExtId ?? this.serieExtId,
    extId: extId ?? this.extId,
    temporada: temporada ?? this.temporada,
    numero: numero ?? this.numero,
    titulo: titulo ?? this.titulo,
    url: url.present ? url.value : this.url,
    capa: capa.present ? capa.value : this.capa,
    extensao: extensao.present ? extensao.value : this.extensao,
    duracaoSeg: duracaoSeg.present ? duracaoSeg.value : this.duracaoSeg,
  );
  EpisodioRow copyWithCompanion(EpisodiosCompanion data) {
    return EpisodioRow(
      id: data.id.present ? data.id.value : this.id,
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      serieExtId: data.serieExtId.present
          ? data.serieExtId.value
          : this.serieExtId,
      extId: data.extId.present ? data.extId.value : this.extId,
      temporada: data.temporada.present ? data.temporada.value : this.temporada,
      numero: data.numero.present ? data.numero.value : this.numero,
      titulo: data.titulo.present ? data.titulo.value : this.titulo,
      url: data.url.present ? data.url.value : this.url,
      capa: data.capa.present ? data.capa.value : this.capa,
      extensao: data.extensao.present ? data.extensao.value : this.extensao,
      duracaoSeg: data.duracaoSeg.present
          ? data.duracaoSeg.value
          : this.duracaoSeg,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EpisodioRow(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('serieExtId: $serieExtId, ')
          ..write('extId: $extId, ')
          ..write('temporada: $temporada, ')
          ..write('numero: $numero, ')
          ..write('titulo: $titulo, ')
          ..write('url: $url, ')
          ..write('capa: $capa, ')
          ..write('extensao: $extensao, ')
          ..write('duracaoSeg: $duracaoSeg')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    listaId,
    serieExtId,
    extId,
    temporada,
    numero,
    titulo,
    url,
    capa,
    extensao,
    duracaoSeg,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EpisodioRow &&
          other.id == this.id &&
          other.listaId == this.listaId &&
          other.serieExtId == this.serieExtId &&
          other.extId == this.extId &&
          other.temporada == this.temporada &&
          other.numero == this.numero &&
          other.titulo == this.titulo &&
          other.url == this.url &&
          other.capa == this.capa &&
          other.extensao == this.extensao &&
          other.duracaoSeg == this.duracaoSeg);
}

class EpisodiosCompanion extends UpdateCompanion<EpisodioRow> {
  final Value<int> id;
  final Value<String> listaId;
  final Value<String> serieExtId;
  final Value<String> extId;
  final Value<int> temporada;
  final Value<int> numero;
  final Value<String> titulo;
  final Value<String?> url;
  final Value<String?> capa;
  final Value<String?> extensao;
  final Value<int?> duracaoSeg;
  const EpisodiosCompanion({
    this.id = const Value.absent(),
    this.listaId = const Value.absent(),
    this.serieExtId = const Value.absent(),
    this.extId = const Value.absent(),
    this.temporada = const Value.absent(),
    this.numero = const Value.absent(),
    this.titulo = const Value.absent(),
    this.url = const Value.absent(),
    this.capa = const Value.absent(),
    this.extensao = const Value.absent(),
    this.duracaoSeg = const Value.absent(),
  });
  EpisodiosCompanion.insert({
    this.id = const Value.absent(),
    required String listaId,
    required String serieExtId,
    required String extId,
    required int temporada,
    required int numero,
    required String titulo,
    this.url = const Value.absent(),
    this.capa = const Value.absent(),
    this.extensao = const Value.absent(),
    this.duracaoSeg = const Value.absent(),
  }) : listaId = Value(listaId),
       serieExtId = Value(serieExtId),
       extId = Value(extId),
       temporada = Value(temporada),
       numero = Value(numero),
       titulo = Value(titulo);
  static Insertable<EpisodioRow> custom({
    Expression<int>? id,
    Expression<String>? listaId,
    Expression<String>? serieExtId,
    Expression<String>? extId,
    Expression<int>? temporada,
    Expression<int>? numero,
    Expression<String>? titulo,
    Expression<String>? url,
    Expression<String>? capa,
    Expression<String>? extensao,
    Expression<int>? duracaoSeg,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (listaId != null) 'lista_id': listaId,
      if (serieExtId != null) 'serie_ext_id': serieExtId,
      if (extId != null) 'ext_id': extId,
      if (temporada != null) 'temporada': temporada,
      if (numero != null) 'numero': numero,
      if (titulo != null) 'titulo': titulo,
      if (url != null) 'url': url,
      if (capa != null) 'capa': capa,
      if (extensao != null) 'extensao': extensao,
      if (duracaoSeg != null) 'duracao_seg': duracaoSeg,
    });
  }

  EpisodiosCompanion copyWith({
    Value<int>? id,
    Value<String>? listaId,
    Value<String>? serieExtId,
    Value<String>? extId,
    Value<int>? temporada,
    Value<int>? numero,
    Value<String>? titulo,
    Value<String?>? url,
    Value<String?>? capa,
    Value<String?>? extensao,
    Value<int?>? duracaoSeg,
  }) {
    return EpisodiosCompanion(
      id: id ?? this.id,
      listaId: listaId ?? this.listaId,
      serieExtId: serieExtId ?? this.serieExtId,
      extId: extId ?? this.extId,
      temporada: temporada ?? this.temporada,
      numero: numero ?? this.numero,
      titulo: titulo ?? this.titulo,
      url: url ?? this.url,
      capa: capa ?? this.capa,
      extensao: extensao ?? this.extensao,
      duracaoSeg: duracaoSeg ?? this.duracaoSeg,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (serieExtId.present) {
      map['serie_ext_id'] = Variable<String>(serieExtId.value);
    }
    if (extId.present) {
      map['ext_id'] = Variable<String>(extId.value);
    }
    if (temporada.present) {
      map['temporada'] = Variable<int>(temporada.value);
    }
    if (numero.present) {
      map['numero'] = Variable<int>(numero.value);
    }
    if (titulo.present) {
      map['titulo'] = Variable<String>(titulo.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (capa.present) {
      map['capa'] = Variable<String>(capa.value);
    }
    if (extensao.present) {
      map['extensao'] = Variable<String>(extensao.value);
    }
    if (duracaoSeg.present) {
      map['duracao_seg'] = Variable<int>(duracaoSeg.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EpisodiosCompanion(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('serieExtId: $serieExtId, ')
          ..write('extId: $extId, ')
          ..write('temporada: $temporada, ')
          ..write('numero: $numero, ')
          ..write('titulo: $titulo, ')
          ..write('url: $url, ')
          ..write('capa: $capa, ')
          ..write('extensao: $extensao, ')
          ..write('duracaoSeg: $duracaoSeg')
          ..write(')'))
        .toString();
  }
}

class $ProgramasEpgTable extends ProgramasEpg
    with TableInfo<$ProgramasEpgTable, ProgramaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgramasEpgTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _canalChaveMeta = const VerificationMeta(
    'canalChave',
  );
  @override
  late final GeneratedColumn<String> canalChave = GeneratedColumn<String>(
    'canal_chave',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _inicioMeta = const VerificationMeta('inicio');
  @override
  late final GeneratedColumn<int> inicio = GeneratedColumn<int>(
    'inicio',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fimMeta = const VerificationMeta('fim');
  @override
  late final GeneratedColumn<int> fim = GeneratedColumn<int>(
    'fim',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tituloMeta = const VerificationMeta('titulo');
  @override
  late final GeneratedColumn<String> titulo = GeneratedColumn<String>(
    'titulo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descricaoMeta = const VerificationMeta(
    'descricao',
  );
  @override
  late final GeneratedColumn<String> descricao = GeneratedColumn<String>(
    'descricao',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    listaId,
    canalChave,
    inicio,
    fim,
    titulo,
    descricao,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'programas_epg';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgramaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('canal_chave')) {
      context.handle(
        _canalChaveMeta,
        canalChave.isAcceptableOrUnknown(data['canal_chave']!, _canalChaveMeta),
      );
    } else if (isInserting) {
      context.missing(_canalChaveMeta);
    }
    if (data.containsKey('inicio')) {
      context.handle(
        _inicioMeta,
        inicio.isAcceptableOrUnknown(data['inicio']!, _inicioMeta),
      );
    } else if (isInserting) {
      context.missing(_inicioMeta);
    }
    if (data.containsKey('fim')) {
      context.handle(
        _fimMeta,
        fim.isAcceptableOrUnknown(data['fim']!, _fimMeta),
      );
    } else if (isInserting) {
      context.missing(_fimMeta);
    }
    if (data.containsKey('titulo')) {
      context.handle(
        _tituloMeta,
        titulo.isAcceptableOrUnknown(data['titulo']!, _tituloMeta),
      );
    } else if (isInserting) {
      context.missing(_tituloMeta);
    }
    if (data.containsKey('descricao')) {
      context.handle(
        _descricaoMeta,
        descricao.isAcceptableOrUnknown(data['descricao']!, _descricaoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ProgramaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgramaRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      canalChave: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}canal_chave'],
      )!,
      inicio: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}inicio'],
      )!,
      fim: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fim'],
      )!,
      titulo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}titulo'],
      )!,
      descricao: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}descricao'],
      ),
    );
  }

  @override
  $ProgramasEpgTable createAlias(String alias) {
    return $ProgramasEpgTable(attachedDatabase, alias);
  }
}

class ProgramaRow extends DataClass implements Insertable<ProgramaRow> {
  final int id;
  final String listaId;
  final String canalChave;
  final int inicio;
  final int fim;
  final String titulo;
  final String? descricao;
  const ProgramaRow({
    required this.id,
    required this.listaId,
    required this.canalChave,
    required this.inicio,
    required this.fim,
    required this.titulo,
    this.descricao,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['lista_id'] = Variable<String>(listaId);
    map['canal_chave'] = Variable<String>(canalChave);
    map['inicio'] = Variable<int>(inicio);
    map['fim'] = Variable<int>(fim);
    map['titulo'] = Variable<String>(titulo);
    if (!nullToAbsent || descricao != null) {
      map['descricao'] = Variable<String>(descricao);
    }
    return map;
  }

  ProgramasEpgCompanion toCompanion(bool nullToAbsent) {
    return ProgramasEpgCompanion(
      id: Value(id),
      listaId: Value(listaId),
      canalChave: Value(canalChave),
      inicio: Value(inicio),
      fim: Value(fim),
      titulo: Value(titulo),
      descricao: descricao == null && nullToAbsent
          ? const Value.absent()
          : Value(descricao),
    );
  }

  factory ProgramaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgramaRow(
      id: serializer.fromJson<int>(json['id']),
      listaId: serializer.fromJson<String>(json['listaId']),
      canalChave: serializer.fromJson<String>(json['canalChave']),
      inicio: serializer.fromJson<int>(json['inicio']),
      fim: serializer.fromJson<int>(json['fim']),
      titulo: serializer.fromJson<String>(json['titulo']),
      descricao: serializer.fromJson<String?>(json['descricao']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'listaId': serializer.toJson<String>(listaId),
      'canalChave': serializer.toJson<String>(canalChave),
      'inicio': serializer.toJson<int>(inicio),
      'fim': serializer.toJson<int>(fim),
      'titulo': serializer.toJson<String>(titulo),
      'descricao': serializer.toJson<String?>(descricao),
    };
  }

  ProgramaRow copyWith({
    int? id,
    String? listaId,
    String? canalChave,
    int? inicio,
    int? fim,
    String? titulo,
    Value<String?> descricao = const Value.absent(),
  }) => ProgramaRow(
    id: id ?? this.id,
    listaId: listaId ?? this.listaId,
    canalChave: canalChave ?? this.canalChave,
    inicio: inicio ?? this.inicio,
    fim: fim ?? this.fim,
    titulo: titulo ?? this.titulo,
    descricao: descricao.present ? descricao.value : this.descricao,
  );
  ProgramaRow copyWithCompanion(ProgramasEpgCompanion data) {
    return ProgramaRow(
      id: data.id.present ? data.id.value : this.id,
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      canalChave: data.canalChave.present
          ? data.canalChave.value
          : this.canalChave,
      inicio: data.inicio.present ? data.inicio.value : this.inicio,
      fim: data.fim.present ? data.fim.value : this.fim,
      titulo: data.titulo.present ? data.titulo.value : this.titulo,
      descricao: data.descricao.present ? data.descricao.value : this.descricao,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgramaRow(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('canalChave: $canalChave, ')
          ..write('inicio: $inicio, ')
          ..write('fim: $fim, ')
          ..write('titulo: $titulo, ')
          ..write('descricao: $descricao')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, listaId, canalChave, inicio, fim, titulo, descricao);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgramaRow &&
          other.id == this.id &&
          other.listaId == this.listaId &&
          other.canalChave == this.canalChave &&
          other.inicio == this.inicio &&
          other.fim == this.fim &&
          other.titulo == this.titulo &&
          other.descricao == this.descricao);
}

class ProgramasEpgCompanion extends UpdateCompanion<ProgramaRow> {
  final Value<int> id;
  final Value<String> listaId;
  final Value<String> canalChave;
  final Value<int> inicio;
  final Value<int> fim;
  final Value<String> titulo;
  final Value<String?> descricao;
  const ProgramasEpgCompanion({
    this.id = const Value.absent(),
    this.listaId = const Value.absent(),
    this.canalChave = const Value.absent(),
    this.inicio = const Value.absent(),
    this.fim = const Value.absent(),
    this.titulo = const Value.absent(),
    this.descricao = const Value.absent(),
  });
  ProgramasEpgCompanion.insert({
    this.id = const Value.absent(),
    required String listaId,
    required String canalChave,
    required int inicio,
    required int fim,
    required String titulo,
    this.descricao = const Value.absent(),
  }) : listaId = Value(listaId),
       canalChave = Value(canalChave),
       inicio = Value(inicio),
       fim = Value(fim),
       titulo = Value(titulo);
  static Insertable<ProgramaRow> custom({
    Expression<int>? id,
    Expression<String>? listaId,
    Expression<String>? canalChave,
    Expression<int>? inicio,
    Expression<int>? fim,
    Expression<String>? titulo,
    Expression<String>? descricao,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (listaId != null) 'lista_id': listaId,
      if (canalChave != null) 'canal_chave': canalChave,
      if (inicio != null) 'inicio': inicio,
      if (fim != null) 'fim': fim,
      if (titulo != null) 'titulo': titulo,
      if (descricao != null) 'descricao': descricao,
    });
  }

  ProgramasEpgCompanion copyWith({
    Value<int>? id,
    Value<String>? listaId,
    Value<String>? canalChave,
    Value<int>? inicio,
    Value<int>? fim,
    Value<String>? titulo,
    Value<String?>? descricao,
  }) {
    return ProgramasEpgCompanion(
      id: id ?? this.id,
      listaId: listaId ?? this.listaId,
      canalChave: canalChave ?? this.canalChave,
      inicio: inicio ?? this.inicio,
      fim: fim ?? this.fim,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (canalChave.present) {
      map['canal_chave'] = Variable<String>(canalChave.value);
    }
    if (inicio.present) {
      map['inicio'] = Variable<int>(inicio.value);
    }
    if (fim.present) {
      map['fim'] = Variable<int>(fim.value);
    }
    if (titulo.present) {
      map['titulo'] = Variable<String>(titulo.value);
    }
    if (descricao.present) {
      map['descricao'] = Variable<String>(descricao.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgramasEpgCompanion(')
          ..write('id: $id, ')
          ..write('listaId: $listaId, ')
          ..write('canalChave: $canalChave, ')
          ..write('inicio: $inicio, ')
          ..write('fim: $fim, ')
          ..write('titulo: $titulo, ')
          ..write('descricao: $descricao')
          ..write(')'))
        .toString();
  }
}

class $ProgressosTable extends Progressos
    with TableInfo<$ProgressosTable, ProgressoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgressosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chaveMeta = const VerificationMeta('chave');
  @override
  late final GeneratedColumn<String> chave = GeneratedColumn<String>(
    'chave',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tipoMeta = const VerificationMeta('tipo');
  @override
  late final GeneratedColumn<String> tipo = GeneratedColumn<String>(
    'tipo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tituloMeta = const VerificationMeta('titulo');
  @override
  late final GeneratedColumn<String> titulo = GeneratedColumn<String>(
    'titulo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _capaMeta = const VerificationMeta('capa');
  @override
  late final GeneratedColumn<String> capa = GeneratedColumn<String>(
    'capa',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _posicaoMsMeta = const VerificationMeta(
    'posicaoMs',
  );
  @override
  late final GeneratedColumn<int> posicaoMs = GeneratedColumn<int>(
    'posicao_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _duracaoMsMeta = const VerificationMeta(
    'duracaoMs',
  );
  @override
  late final GeneratedColumn<int> duracaoMs = GeneratedColumn<int>(
    'duracao_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _concluidoMeta = const VerificationMeta(
    'concluido',
  );
  @override
  late final GeneratedColumn<bool> concluido = GeneratedColumn<bool>(
    'concluido',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("concluido" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _atualizadoEmMeta = const VerificationMeta(
    'atualizadoEm',
  );
  @override
  late final GeneratedColumn<int> atualizadoEm = GeneratedColumn<int>(
    'atualizado_em',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extraMeta = const VerificationMeta('extra');
  @override
  late final GeneratedColumn<String> extra = GeneratedColumn<String>(
    'extra',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    listaId,
    chave,
    tipo,
    titulo,
    capa,
    posicaoMs,
    duracaoMs,
    concluido,
    atualizadoEm,
    extra,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progressos';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressoRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('chave')) {
      context.handle(
        _chaveMeta,
        chave.isAcceptableOrUnknown(data['chave']!, _chaveMeta),
      );
    } else if (isInserting) {
      context.missing(_chaveMeta);
    }
    if (data.containsKey('tipo')) {
      context.handle(
        _tipoMeta,
        tipo.isAcceptableOrUnknown(data['tipo']!, _tipoMeta),
      );
    } else if (isInserting) {
      context.missing(_tipoMeta);
    }
    if (data.containsKey('titulo')) {
      context.handle(
        _tituloMeta,
        titulo.isAcceptableOrUnknown(data['titulo']!, _tituloMeta),
      );
    } else if (isInserting) {
      context.missing(_tituloMeta);
    }
    if (data.containsKey('capa')) {
      context.handle(
        _capaMeta,
        capa.isAcceptableOrUnknown(data['capa']!, _capaMeta),
      );
    }
    if (data.containsKey('posicao_ms')) {
      context.handle(
        _posicaoMsMeta,
        posicaoMs.isAcceptableOrUnknown(data['posicao_ms']!, _posicaoMsMeta),
      );
    }
    if (data.containsKey('duracao_ms')) {
      context.handle(
        _duracaoMsMeta,
        duracaoMs.isAcceptableOrUnknown(data['duracao_ms']!, _duracaoMsMeta),
      );
    }
    if (data.containsKey('concluido')) {
      context.handle(
        _concluidoMeta,
        concluido.isAcceptableOrUnknown(data['concluido']!, _concluidoMeta),
      );
    }
    if (data.containsKey('atualizado_em')) {
      context.handle(
        _atualizadoEmMeta,
        atualizadoEm.isAcceptableOrUnknown(
          data['atualizado_em']!,
          _atualizadoEmMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_atualizadoEmMeta);
    }
    if (data.containsKey('extra')) {
      context.handle(
        _extraMeta,
        extra.isAcceptableOrUnknown(data['extra']!, _extraMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {listaId, chave};
  @override
  ProgressoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressoRow(
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      chave: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chave'],
      )!,
      tipo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipo'],
      )!,
      titulo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}titulo'],
      )!,
      capa: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}capa'],
      ),
      posicaoMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}posicao_ms'],
      )!,
      duracaoMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duracao_ms'],
      )!,
      concluido: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}concluido'],
      )!,
      atualizadoEm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}atualizado_em'],
      )!,
      extra: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extra'],
      ),
    );
  }

  @override
  $ProgressosTable createAlias(String alias) {
    return $ProgressosTable(attachedDatabase, alias);
  }
}

class ProgressoRow extends DataClass implements Insertable<ProgressoRow> {
  final String listaId;

  /// `filme:ID` | `ep:ID` | `canal:ID`
  final String chave;
  final String tipo;
  final String titulo;
  final String? capa;
  final int posicaoMs;
  final int duracaoMs;
  final bool concluido;
  final int atualizadoEm;

  /// JSON com dados extras (série, temporada, episódio, extensão...).
  final String? extra;
  const ProgressoRow({
    required this.listaId,
    required this.chave,
    required this.tipo,
    required this.titulo,
    this.capa,
    required this.posicaoMs,
    required this.duracaoMs,
    required this.concluido,
    required this.atualizadoEm,
    this.extra,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['lista_id'] = Variable<String>(listaId);
    map['chave'] = Variable<String>(chave);
    map['tipo'] = Variable<String>(tipo);
    map['titulo'] = Variable<String>(titulo);
    if (!nullToAbsent || capa != null) {
      map['capa'] = Variable<String>(capa);
    }
    map['posicao_ms'] = Variable<int>(posicaoMs);
    map['duracao_ms'] = Variable<int>(duracaoMs);
    map['concluido'] = Variable<bool>(concluido);
    map['atualizado_em'] = Variable<int>(atualizadoEm);
    if (!nullToAbsent || extra != null) {
      map['extra'] = Variable<String>(extra);
    }
    return map;
  }

  ProgressosCompanion toCompanion(bool nullToAbsent) {
    return ProgressosCompanion(
      listaId: Value(listaId),
      chave: Value(chave),
      tipo: Value(tipo),
      titulo: Value(titulo),
      capa: capa == null && nullToAbsent ? const Value.absent() : Value(capa),
      posicaoMs: Value(posicaoMs),
      duracaoMs: Value(duracaoMs),
      concluido: Value(concluido),
      atualizadoEm: Value(atualizadoEm),
      extra: extra == null && nullToAbsent
          ? const Value.absent()
          : Value(extra),
    );
  }

  factory ProgressoRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressoRow(
      listaId: serializer.fromJson<String>(json['listaId']),
      chave: serializer.fromJson<String>(json['chave']),
      tipo: serializer.fromJson<String>(json['tipo']),
      titulo: serializer.fromJson<String>(json['titulo']),
      capa: serializer.fromJson<String?>(json['capa']),
      posicaoMs: serializer.fromJson<int>(json['posicaoMs']),
      duracaoMs: serializer.fromJson<int>(json['duracaoMs']),
      concluido: serializer.fromJson<bool>(json['concluido']),
      atualizadoEm: serializer.fromJson<int>(json['atualizadoEm']),
      extra: serializer.fromJson<String?>(json['extra']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'listaId': serializer.toJson<String>(listaId),
      'chave': serializer.toJson<String>(chave),
      'tipo': serializer.toJson<String>(tipo),
      'titulo': serializer.toJson<String>(titulo),
      'capa': serializer.toJson<String?>(capa),
      'posicaoMs': serializer.toJson<int>(posicaoMs),
      'duracaoMs': serializer.toJson<int>(duracaoMs),
      'concluido': serializer.toJson<bool>(concluido),
      'atualizadoEm': serializer.toJson<int>(atualizadoEm),
      'extra': serializer.toJson<String?>(extra),
    };
  }

  ProgressoRow copyWith({
    String? listaId,
    String? chave,
    String? tipo,
    String? titulo,
    Value<String?> capa = const Value.absent(),
    int? posicaoMs,
    int? duracaoMs,
    bool? concluido,
    int? atualizadoEm,
    Value<String?> extra = const Value.absent(),
  }) => ProgressoRow(
    listaId: listaId ?? this.listaId,
    chave: chave ?? this.chave,
    tipo: tipo ?? this.tipo,
    titulo: titulo ?? this.titulo,
    capa: capa.present ? capa.value : this.capa,
    posicaoMs: posicaoMs ?? this.posicaoMs,
    duracaoMs: duracaoMs ?? this.duracaoMs,
    concluido: concluido ?? this.concluido,
    atualizadoEm: atualizadoEm ?? this.atualizadoEm,
    extra: extra.present ? extra.value : this.extra,
  );
  ProgressoRow copyWithCompanion(ProgressosCompanion data) {
    return ProgressoRow(
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      chave: data.chave.present ? data.chave.value : this.chave,
      tipo: data.tipo.present ? data.tipo.value : this.tipo,
      titulo: data.titulo.present ? data.titulo.value : this.titulo,
      capa: data.capa.present ? data.capa.value : this.capa,
      posicaoMs: data.posicaoMs.present ? data.posicaoMs.value : this.posicaoMs,
      duracaoMs: data.duracaoMs.present ? data.duracaoMs.value : this.duracaoMs,
      concluido: data.concluido.present ? data.concluido.value : this.concluido,
      atualizadoEm: data.atualizadoEm.present
          ? data.atualizadoEm.value
          : this.atualizadoEm,
      extra: data.extra.present ? data.extra.value : this.extra,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressoRow(')
          ..write('listaId: $listaId, ')
          ..write('chave: $chave, ')
          ..write('tipo: $tipo, ')
          ..write('titulo: $titulo, ')
          ..write('capa: $capa, ')
          ..write('posicaoMs: $posicaoMs, ')
          ..write('duracaoMs: $duracaoMs, ')
          ..write('concluido: $concluido, ')
          ..write('atualizadoEm: $atualizadoEm, ')
          ..write('extra: $extra')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    listaId,
    chave,
    tipo,
    titulo,
    capa,
    posicaoMs,
    duracaoMs,
    concluido,
    atualizadoEm,
    extra,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressoRow &&
          other.listaId == this.listaId &&
          other.chave == this.chave &&
          other.tipo == this.tipo &&
          other.titulo == this.titulo &&
          other.capa == this.capa &&
          other.posicaoMs == this.posicaoMs &&
          other.duracaoMs == this.duracaoMs &&
          other.concluido == this.concluido &&
          other.atualizadoEm == this.atualizadoEm &&
          other.extra == this.extra);
}

class ProgressosCompanion extends UpdateCompanion<ProgressoRow> {
  final Value<String> listaId;
  final Value<String> chave;
  final Value<String> tipo;
  final Value<String> titulo;
  final Value<String?> capa;
  final Value<int> posicaoMs;
  final Value<int> duracaoMs;
  final Value<bool> concluido;
  final Value<int> atualizadoEm;
  final Value<String?> extra;
  final Value<int> rowid;
  const ProgressosCompanion({
    this.listaId = const Value.absent(),
    this.chave = const Value.absent(),
    this.tipo = const Value.absent(),
    this.titulo = const Value.absent(),
    this.capa = const Value.absent(),
    this.posicaoMs = const Value.absent(),
    this.duracaoMs = const Value.absent(),
    this.concluido = const Value.absent(),
    this.atualizadoEm = const Value.absent(),
    this.extra = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressosCompanion.insert({
    required String listaId,
    required String chave,
    required String tipo,
    required String titulo,
    this.capa = const Value.absent(),
    this.posicaoMs = const Value.absent(),
    this.duracaoMs = const Value.absent(),
    this.concluido = const Value.absent(),
    required int atualizadoEm,
    this.extra = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : listaId = Value(listaId),
       chave = Value(chave),
       tipo = Value(tipo),
       titulo = Value(titulo),
       atualizadoEm = Value(atualizadoEm);
  static Insertable<ProgressoRow> custom({
    Expression<String>? listaId,
    Expression<String>? chave,
    Expression<String>? tipo,
    Expression<String>? titulo,
    Expression<String>? capa,
    Expression<int>? posicaoMs,
    Expression<int>? duracaoMs,
    Expression<bool>? concluido,
    Expression<int>? atualizadoEm,
    Expression<String>? extra,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (listaId != null) 'lista_id': listaId,
      if (chave != null) 'chave': chave,
      if (tipo != null) 'tipo': tipo,
      if (titulo != null) 'titulo': titulo,
      if (capa != null) 'capa': capa,
      if (posicaoMs != null) 'posicao_ms': posicaoMs,
      if (duracaoMs != null) 'duracao_ms': duracaoMs,
      if (concluido != null) 'concluido': concluido,
      if (atualizadoEm != null) 'atualizado_em': atualizadoEm,
      if (extra != null) 'extra': extra,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressosCompanion copyWith({
    Value<String>? listaId,
    Value<String>? chave,
    Value<String>? tipo,
    Value<String>? titulo,
    Value<String?>? capa,
    Value<int>? posicaoMs,
    Value<int>? duracaoMs,
    Value<bool>? concluido,
    Value<int>? atualizadoEm,
    Value<String?>? extra,
    Value<int>? rowid,
  }) {
    return ProgressosCompanion(
      listaId: listaId ?? this.listaId,
      chave: chave ?? this.chave,
      tipo: tipo ?? this.tipo,
      titulo: titulo ?? this.titulo,
      capa: capa ?? this.capa,
      posicaoMs: posicaoMs ?? this.posicaoMs,
      duracaoMs: duracaoMs ?? this.duracaoMs,
      concluido: concluido ?? this.concluido,
      atualizadoEm: atualizadoEm ?? this.atualizadoEm,
      extra: extra ?? this.extra,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (chave.present) {
      map['chave'] = Variable<String>(chave.value);
    }
    if (tipo.present) {
      map['tipo'] = Variable<String>(tipo.value);
    }
    if (titulo.present) {
      map['titulo'] = Variable<String>(titulo.value);
    }
    if (capa.present) {
      map['capa'] = Variable<String>(capa.value);
    }
    if (posicaoMs.present) {
      map['posicao_ms'] = Variable<int>(posicaoMs.value);
    }
    if (duracaoMs.present) {
      map['duracao_ms'] = Variable<int>(duracaoMs.value);
    }
    if (concluido.present) {
      map['concluido'] = Variable<bool>(concluido.value);
    }
    if (atualizadoEm.present) {
      map['atualizado_em'] = Variable<int>(atualizadoEm.value);
    }
    if (extra.present) {
      map['extra'] = Variable<String>(extra.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressosCompanion(')
          ..write('listaId: $listaId, ')
          ..write('chave: $chave, ')
          ..write('tipo: $tipo, ')
          ..write('titulo: $titulo, ')
          ..write('capa: $capa, ')
          ..write('posicaoMs: $posicaoMs, ')
          ..write('duracaoMs: $duracaoMs, ')
          ..write('concluido: $concluido, ')
          ..write('atualizadoEm: $atualizadoEm, ')
          ..write('extra: $extra, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FavoritosTable extends Favoritos
    with TableInfo<$FavoritosTable, FavoritoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoritosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tipoMeta = const VerificationMeta('tipo');
  @override
  late final GeneratedColumn<String> tipo = GeneratedColumn<String>(
    'tipo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extIdMeta = const VerificationMeta('extId');
  @override
  late final GeneratedColumn<String> extId = GeneratedColumn<String>(
    'ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _adicionadoEmMeta = const VerificationMeta(
    'adicionadoEm',
  );
  @override
  late final GeneratedColumn<int> adicionadoEm = GeneratedColumn<int>(
    'adicionado_em',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [listaId, tipo, extId, adicionadoEm];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favoritos';
  @override
  VerificationContext validateIntegrity(
    Insertable<FavoritoRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('tipo')) {
      context.handle(
        _tipoMeta,
        tipo.isAcceptableOrUnknown(data['tipo']!, _tipoMeta),
      );
    } else if (isInserting) {
      context.missing(_tipoMeta);
    }
    if (data.containsKey('ext_id')) {
      context.handle(
        _extIdMeta,
        extId.isAcceptableOrUnknown(data['ext_id']!, _extIdMeta),
      );
    } else if (isInserting) {
      context.missing(_extIdMeta);
    }
    if (data.containsKey('adicionado_em')) {
      context.handle(
        _adicionadoEmMeta,
        adicionadoEm.isAcceptableOrUnknown(
          data['adicionado_em']!,
          _adicionadoEmMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_adicionadoEmMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {listaId, tipo, extId};
  @override
  FavoritoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FavoritoRow(
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      tipo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipo'],
      )!,
      extId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext_id'],
      )!,
      adicionadoEm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}adicionado_em'],
      )!,
    );
  }

  @override
  $FavoritosTable createAlias(String alias) {
    return $FavoritosTable(attachedDatabase, alias);
  }
}

class FavoritoRow extends DataClass implements Insertable<FavoritoRow> {
  final String listaId;
  final String tipo;
  final String extId;
  final int adicionadoEm;
  const FavoritoRow({
    required this.listaId,
    required this.tipo,
    required this.extId,
    required this.adicionadoEm,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['lista_id'] = Variable<String>(listaId);
    map['tipo'] = Variable<String>(tipo);
    map['ext_id'] = Variable<String>(extId);
    map['adicionado_em'] = Variable<int>(adicionadoEm);
    return map;
  }

  FavoritosCompanion toCompanion(bool nullToAbsent) {
    return FavoritosCompanion(
      listaId: Value(listaId),
      tipo: Value(tipo),
      extId: Value(extId),
      adicionadoEm: Value(adicionadoEm),
    );
  }

  factory FavoritoRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FavoritoRow(
      listaId: serializer.fromJson<String>(json['listaId']),
      tipo: serializer.fromJson<String>(json['tipo']),
      extId: serializer.fromJson<String>(json['extId']),
      adicionadoEm: serializer.fromJson<int>(json['adicionadoEm']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'listaId': serializer.toJson<String>(listaId),
      'tipo': serializer.toJson<String>(tipo),
      'extId': serializer.toJson<String>(extId),
      'adicionadoEm': serializer.toJson<int>(adicionadoEm),
    };
  }

  FavoritoRow copyWith({
    String? listaId,
    String? tipo,
    String? extId,
    int? adicionadoEm,
  }) => FavoritoRow(
    listaId: listaId ?? this.listaId,
    tipo: tipo ?? this.tipo,
    extId: extId ?? this.extId,
    adicionadoEm: adicionadoEm ?? this.adicionadoEm,
  );
  FavoritoRow copyWithCompanion(FavoritosCompanion data) {
    return FavoritoRow(
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      tipo: data.tipo.present ? data.tipo.value : this.tipo,
      extId: data.extId.present ? data.extId.value : this.extId,
      adicionadoEm: data.adicionadoEm.present
          ? data.adicionadoEm.value
          : this.adicionadoEm,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FavoritoRow(')
          ..write('listaId: $listaId, ')
          ..write('tipo: $tipo, ')
          ..write('extId: $extId, ')
          ..write('adicionadoEm: $adicionadoEm')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(listaId, tipo, extId, adicionadoEm);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FavoritoRow &&
          other.listaId == this.listaId &&
          other.tipo == this.tipo &&
          other.extId == this.extId &&
          other.adicionadoEm == this.adicionadoEm);
}

class FavoritosCompanion extends UpdateCompanion<FavoritoRow> {
  final Value<String> listaId;
  final Value<String> tipo;
  final Value<String> extId;
  final Value<int> adicionadoEm;
  final Value<int> rowid;
  const FavoritosCompanion({
    this.listaId = const Value.absent(),
    this.tipo = const Value.absent(),
    this.extId = const Value.absent(),
    this.adicionadoEm = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FavoritosCompanion.insert({
    required String listaId,
    required String tipo,
    required String extId,
    required int adicionadoEm,
    this.rowid = const Value.absent(),
  }) : listaId = Value(listaId),
       tipo = Value(tipo),
       extId = Value(extId),
       adicionadoEm = Value(adicionadoEm);
  static Insertable<FavoritoRow> custom({
    Expression<String>? listaId,
    Expression<String>? tipo,
    Expression<String>? extId,
    Expression<int>? adicionadoEm,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (listaId != null) 'lista_id': listaId,
      if (tipo != null) 'tipo': tipo,
      if (extId != null) 'ext_id': extId,
      if (adicionadoEm != null) 'adicionado_em': adicionadoEm,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FavoritosCompanion copyWith({
    Value<String>? listaId,
    Value<String>? tipo,
    Value<String>? extId,
    Value<int>? adicionadoEm,
    Value<int>? rowid,
  }) {
    return FavoritosCompanion(
      listaId: listaId ?? this.listaId,
      tipo: tipo ?? this.tipo,
      extId: extId ?? this.extId,
      adicionadoEm: adicionadoEm ?? this.adicionadoEm,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (tipo.present) {
      map['tipo'] = Variable<String>(tipo.value);
    }
    if (extId.present) {
      map['ext_id'] = Variable<String>(extId.value);
    }
    if (adicionadoEm.present) {
      map['adicionado_em'] = Variable<int>(adicionadoEm.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoritosCompanion(')
          ..write('listaId: $listaId, ')
          ..write('tipo: $tipo, ')
          ..write('extId: $extId, ')
          ..write('adicionadoEm: $adicionadoEm, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CanaisRecentesTable extends CanaisRecentes
    with TableInfo<$CanaisRecentesTable, RecenteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CanaisRecentesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extIdMeta = const VerificationMeta('extId');
  @override
  late final GeneratedColumn<String> extId = GeneratedColumn<String>(
    'ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assistidoEmMeta = const VerificationMeta(
    'assistidoEm',
  );
  @override
  late final GeneratedColumn<int> assistidoEm = GeneratedColumn<int>(
    'assistido_em',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [listaId, extId, assistidoEm];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'canais_recentes';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecenteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('ext_id')) {
      context.handle(
        _extIdMeta,
        extId.isAcceptableOrUnknown(data['ext_id']!, _extIdMeta),
      );
    } else if (isInserting) {
      context.missing(_extIdMeta);
    }
    if (data.containsKey('assistido_em')) {
      context.handle(
        _assistidoEmMeta,
        assistidoEm.isAcceptableOrUnknown(
          data['assistido_em']!,
          _assistidoEmMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_assistidoEmMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {listaId, extId};
  @override
  RecenteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecenteRow(
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      extId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext_id'],
      )!,
      assistidoEm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}assistido_em'],
      )!,
    );
  }

  @override
  $CanaisRecentesTable createAlias(String alias) {
    return $CanaisRecentesTable(attachedDatabase, alias);
  }
}

class RecenteRow extends DataClass implements Insertable<RecenteRow> {
  final String listaId;
  final String extId;
  final int assistidoEm;
  const RecenteRow({
    required this.listaId,
    required this.extId,
    required this.assistidoEm,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['lista_id'] = Variable<String>(listaId);
    map['ext_id'] = Variable<String>(extId);
    map['assistido_em'] = Variable<int>(assistidoEm);
    return map;
  }

  CanaisRecentesCompanion toCompanion(bool nullToAbsent) {
    return CanaisRecentesCompanion(
      listaId: Value(listaId),
      extId: Value(extId),
      assistidoEm: Value(assistidoEm),
    );
  }

  factory RecenteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecenteRow(
      listaId: serializer.fromJson<String>(json['listaId']),
      extId: serializer.fromJson<String>(json['extId']),
      assistidoEm: serializer.fromJson<int>(json['assistidoEm']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'listaId': serializer.toJson<String>(listaId),
      'extId': serializer.toJson<String>(extId),
      'assistidoEm': serializer.toJson<int>(assistidoEm),
    };
  }

  RecenteRow copyWith({String? listaId, String? extId, int? assistidoEm}) =>
      RecenteRow(
        listaId: listaId ?? this.listaId,
        extId: extId ?? this.extId,
        assistidoEm: assistidoEm ?? this.assistidoEm,
      );
  RecenteRow copyWithCompanion(CanaisRecentesCompanion data) {
    return RecenteRow(
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      extId: data.extId.present ? data.extId.value : this.extId,
      assistidoEm: data.assistidoEm.present
          ? data.assistidoEm.value
          : this.assistidoEm,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecenteRow(')
          ..write('listaId: $listaId, ')
          ..write('extId: $extId, ')
          ..write('assistidoEm: $assistidoEm')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(listaId, extId, assistidoEm);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecenteRow &&
          other.listaId == this.listaId &&
          other.extId == this.extId &&
          other.assistidoEm == this.assistidoEm);
}

class CanaisRecentesCompanion extends UpdateCompanion<RecenteRow> {
  final Value<String> listaId;
  final Value<String> extId;
  final Value<int> assistidoEm;
  final Value<int> rowid;
  const CanaisRecentesCompanion({
    this.listaId = const Value.absent(),
    this.extId = const Value.absent(),
    this.assistidoEm = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CanaisRecentesCompanion.insert({
    required String listaId,
    required String extId,
    required int assistidoEm,
    this.rowid = const Value.absent(),
  }) : listaId = Value(listaId),
       extId = Value(extId),
       assistidoEm = Value(assistidoEm);
  static Insertable<RecenteRow> custom({
    Expression<String>? listaId,
    Expression<String>? extId,
    Expression<int>? assistidoEm,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (listaId != null) 'lista_id': listaId,
      if (extId != null) 'ext_id': extId,
      if (assistidoEm != null) 'assistido_em': assistidoEm,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CanaisRecentesCompanion copyWith({
    Value<String>? listaId,
    Value<String>? extId,
    Value<int>? assistidoEm,
    Value<int>? rowid,
  }) {
    return CanaisRecentesCompanion(
      listaId: listaId ?? this.listaId,
      extId: extId ?? this.extId,
      assistidoEm: assistidoEm ?? this.assistidoEm,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (extId.present) {
      map['ext_id'] = Variable<String>(extId.value);
    }
    if (assistidoEm.present) {
      map['assistido_em'] = Variable<int>(assistidoEm.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CanaisRecentesCompanion(')
          ..write('listaId: $listaId, ')
          ..write('extId: $extId, ')
          ..write('assistidoEm: $assistidoEm, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncInfoTable extends SyncInfo with TableInfo<$SyncInfoTable, SyncRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncInfoTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ultimaAtualizacaoMeta = const VerificationMeta(
    'ultimaAtualizacao',
  );
  @override
  late final GeneratedColumn<int> ultimaAtualizacao = GeneratedColumn<int>(
    'ultima_atualizacao',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ultimoEpgMeta = const VerificationMeta(
    'ultimoEpg',
  );
  @override
  late final GeneratedColumn<int> ultimoEpg = GeneratedColumn<int>(
    'ultimo_epg',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalCanaisMeta = const VerificationMeta(
    'totalCanais',
  );
  @override
  late final GeneratedColumn<int> totalCanais = GeneratedColumn<int>(
    'total_canais',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalFilmesMeta = const VerificationMeta(
    'totalFilmes',
  );
  @override
  late final GeneratedColumn<int> totalFilmes = GeneratedColumn<int>(
    'total_filmes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalSeriesMeta = const VerificationMeta(
    'totalSeries',
  );
  @override
  late final GeneratedColumn<int> totalSeries = GeneratedColumn<int>(
    'total_series',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _ignoradasMeta = const VerificationMeta(
    'ignoradas',
  );
  @override
  late final GeneratedColumn<int> ignoradas = GeneratedColumn<int>(
    'ignoradas',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _epgUrlMeta = const VerificationMeta('epgUrl');
  @override
  late final GeneratedColumn<String> epgUrl = GeneratedColumn<String>(
    'epg_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    listaId,
    ultimaAtualizacao,
    ultimoEpg,
    totalCanais,
    totalFilmes,
    totalSeries,
    ignoradas,
    epgUrl,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_info';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('ultima_atualizacao')) {
      context.handle(
        _ultimaAtualizacaoMeta,
        ultimaAtualizacao.isAcceptableOrUnknown(
          data['ultima_atualizacao']!,
          _ultimaAtualizacaoMeta,
        ),
      );
    }
    if (data.containsKey('ultimo_epg')) {
      context.handle(
        _ultimoEpgMeta,
        ultimoEpg.isAcceptableOrUnknown(data['ultimo_epg']!, _ultimoEpgMeta),
      );
    }
    if (data.containsKey('total_canais')) {
      context.handle(
        _totalCanaisMeta,
        totalCanais.isAcceptableOrUnknown(
          data['total_canais']!,
          _totalCanaisMeta,
        ),
      );
    }
    if (data.containsKey('total_filmes')) {
      context.handle(
        _totalFilmesMeta,
        totalFilmes.isAcceptableOrUnknown(
          data['total_filmes']!,
          _totalFilmesMeta,
        ),
      );
    }
    if (data.containsKey('total_series')) {
      context.handle(
        _totalSeriesMeta,
        totalSeries.isAcceptableOrUnknown(
          data['total_series']!,
          _totalSeriesMeta,
        ),
      );
    }
    if (data.containsKey('ignoradas')) {
      context.handle(
        _ignoradasMeta,
        ignoradas.isAcceptableOrUnknown(data['ignoradas']!, _ignoradasMeta),
      );
    }
    if (data.containsKey('epg_url')) {
      context.handle(
        _epgUrlMeta,
        epgUrl.isAcceptableOrUnknown(data['epg_url']!, _epgUrlMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {listaId};
  @override
  SyncRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncRow(
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      ultimaAtualizacao: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ultima_atualizacao'],
      ),
      ultimoEpg: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ultimo_epg'],
      ),
      totalCanais: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_canais'],
      )!,
      totalFilmes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_filmes'],
      )!,
      totalSeries: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_series'],
      )!,
      ignoradas: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ignoradas'],
      )!,
      epgUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}epg_url'],
      ),
    );
  }

  @override
  $SyncInfoTable createAlias(String alias) {
    return $SyncInfoTable(attachedDatabase, alias);
  }
}

class SyncRow extends DataClass implements Insertable<SyncRow> {
  final String listaId;
  final int? ultimaAtualizacao;
  final int? ultimoEpg;
  final int totalCanais;
  final int totalFilmes;
  final int totalSeries;
  final int ignoradas;
  final String? epgUrl;
  const SyncRow({
    required this.listaId,
    this.ultimaAtualizacao,
    this.ultimoEpg,
    required this.totalCanais,
    required this.totalFilmes,
    required this.totalSeries,
    required this.ignoradas,
    this.epgUrl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['lista_id'] = Variable<String>(listaId);
    if (!nullToAbsent || ultimaAtualizacao != null) {
      map['ultima_atualizacao'] = Variable<int>(ultimaAtualizacao);
    }
    if (!nullToAbsent || ultimoEpg != null) {
      map['ultimo_epg'] = Variable<int>(ultimoEpg);
    }
    map['total_canais'] = Variable<int>(totalCanais);
    map['total_filmes'] = Variable<int>(totalFilmes);
    map['total_series'] = Variable<int>(totalSeries);
    map['ignoradas'] = Variable<int>(ignoradas);
    if (!nullToAbsent || epgUrl != null) {
      map['epg_url'] = Variable<String>(epgUrl);
    }
    return map;
  }

  SyncInfoCompanion toCompanion(bool nullToAbsent) {
    return SyncInfoCompanion(
      listaId: Value(listaId),
      ultimaAtualizacao: ultimaAtualizacao == null && nullToAbsent
          ? const Value.absent()
          : Value(ultimaAtualizacao),
      ultimoEpg: ultimoEpg == null && nullToAbsent
          ? const Value.absent()
          : Value(ultimoEpg),
      totalCanais: Value(totalCanais),
      totalFilmes: Value(totalFilmes),
      totalSeries: Value(totalSeries),
      ignoradas: Value(ignoradas),
      epgUrl: epgUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(epgUrl),
    );
  }

  factory SyncRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncRow(
      listaId: serializer.fromJson<String>(json['listaId']),
      ultimaAtualizacao: serializer.fromJson<int?>(json['ultimaAtualizacao']),
      ultimoEpg: serializer.fromJson<int?>(json['ultimoEpg']),
      totalCanais: serializer.fromJson<int>(json['totalCanais']),
      totalFilmes: serializer.fromJson<int>(json['totalFilmes']),
      totalSeries: serializer.fromJson<int>(json['totalSeries']),
      ignoradas: serializer.fromJson<int>(json['ignoradas']),
      epgUrl: serializer.fromJson<String?>(json['epgUrl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'listaId': serializer.toJson<String>(listaId),
      'ultimaAtualizacao': serializer.toJson<int?>(ultimaAtualizacao),
      'ultimoEpg': serializer.toJson<int?>(ultimoEpg),
      'totalCanais': serializer.toJson<int>(totalCanais),
      'totalFilmes': serializer.toJson<int>(totalFilmes),
      'totalSeries': serializer.toJson<int>(totalSeries),
      'ignoradas': serializer.toJson<int>(ignoradas),
      'epgUrl': serializer.toJson<String?>(epgUrl),
    };
  }

  SyncRow copyWith({
    String? listaId,
    Value<int?> ultimaAtualizacao = const Value.absent(),
    Value<int?> ultimoEpg = const Value.absent(),
    int? totalCanais,
    int? totalFilmes,
    int? totalSeries,
    int? ignoradas,
    Value<String?> epgUrl = const Value.absent(),
  }) => SyncRow(
    listaId: listaId ?? this.listaId,
    ultimaAtualizacao: ultimaAtualizacao.present
        ? ultimaAtualizacao.value
        : this.ultimaAtualizacao,
    ultimoEpg: ultimoEpg.present ? ultimoEpg.value : this.ultimoEpg,
    totalCanais: totalCanais ?? this.totalCanais,
    totalFilmes: totalFilmes ?? this.totalFilmes,
    totalSeries: totalSeries ?? this.totalSeries,
    ignoradas: ignoradas ?? this.ignoradas,
    epgUrl: epgUrl.present ? epgUrl.value : this.epgUrl,
  );
  SyncRow copyWithCompanion(SyncInfoCompanion data) {
    return SyncRow(
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      ultimaAtualizacao: data.ultimaAtualizacao.present
          ? data.ultimaAtualizacao.value
          : this.ultimaAtualizacao,
      ultimoEpg: data.ultimoEpg.present ? data.ultimoEpg.value : this.ultimoEpg,
      totalCanais: data.totalCanais.present
          ? data.totalCanais.value
          : this.totalCanais,
      totalFilmes: data.totalFilmes.present
          ? data.totalFilmes.value
          : this.totalFilmes,
      totalSeries: data.totalSeries.present
          ? data.totalSeries.value
          : this.totalSeries,
      ignoradas: data.ignoradas.present ? data.ignoradas.value : this.ignoradas,
      epgUrl: data.epgUrl.present ? data.epgUrl.value : this.epgUrl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncRow(')
          ..write('listaId: $listaId, ')
          ..write('ultimaAtualizacao: $ultimaAtualizacao, ')
          ..write('ultimoEpg: $ultimoEpg, ')
          ..write('totalCanais: $totalCanais, ')
          ..write('totalFilmes: $totalFilmes, ')
          ..write('totalSeries: $totalSeries, ')
          ..write('ignoradas: $ignoradas, ')
          ..write('epgUrl: $epgUrl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    listaId,
    ultimaAtualizacao,
    ultimoEpg,
    totalCanais,
    totalFilmes,
    totalSeries,
    ignoradas,
    epgUrl,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncRow &&
          other.listaId == this.listaId &&
          other.ultimaAtualizacao == this.ultimaAtualizacao &&
          other.ultimoEpg == this.ultimoEpg &&
          other.totalCanais == this.totalCanais &&
          other.totalFilmes == this.totalFilmes &&
          other.totalSeries == this.totalSeries &&
          other.ignoradas == this.ignoradas &&
          other.epgUrl == this.epgUrl);
}

class SyncInfoCompanion extends UpdateCompanion<SyncRow> {
  final Value<String> listaId;
  final Value<int?> ultimaAtualizacao;
  final Value<int?> ultimoEpg;
  final Value<int> totalCanais;
  final Value<int> totalFilmes;
  final Value<int> totalSeries;
  final Value<int> ignoradas;
  final Value<String?> epgUrl;
  final Value<int> rowid;
  const SyncInfoCompanion({
    this.listaId = const Value.absent(),
    this.ultimaAtualizacao = const Value.absent(),
    this.ultimoEpg = const Value.absent(),
    this.totalCanais = const Value.absent(),
    this.totalFilmes = const Value.absent(),
    this.totalSeries = const Value.absent(),
    this.ignoradas = const Value.absent(),
    this.epgUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncInfoCompanion.insert({
    required String listaId,
    this.ultimaAtualizacao = const Value.absent(),
    this.ultimoEpg = const Value.absent(),
    this.totalCanais = const Value.absent(),
    this.totalFilmes = const Value.absent(),
    this.totalSeries = const Value.absent(),
    this.ignoradas = const Value.absent(),
    this.epgUrl = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : listaId = Value(listaId);
  static Insertable<SyncRow> custom({
    Expression<String>? listaId,
    Expression<int>? ultimaAtualizacao,
    Expression<int>? ultimoEpg,
    Expression<int>? totalCanais,
    Expression<int>? totalFilmes,
    Expression<int>? totalSeries,
    Expression<int>? ignoradas,
    Expression<String>? epgUrl,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (listaId != null) 'lista_id': listaId,
      if (ultimaAtualizacao != null) 'ultima_atualizacao': ultimaAtualizacao,
      if (ultimoEpg != null) 'ultimo_epg': ultimoEpg,
      if (totalCanais != null) 'total_canais': totalCanais,
      if (totalFilmes != null) 'total_filmes': totalFilmes,
      if (totalSeries != null) 'total_series': totalSeries,
      if (ignoradas != null) 'ignoradas': ignoradas,
      if (epgUrl != null) 'epg_url': epgUrl,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncInfoCompanion copyWith({
    Value<String>? listaId,
    Value<int?>? ultimaAtualizacao,
    Value<int?>? ultimoEpg,
    Value<int>? totalCanais,
    Value<int>? totalFilmes,
    Value<int>? totalSeries,
    Value<int>? ignoradas,
    Value<String?>? epgUrl,
    Value<int>? rowid,
  }) {
    return SyncInfoCompanion(
      listaId: listaId ?? this.listaId,
      ultimaAtualizacao: ultimaAtualizacao ?? this.ultimaAtualizacao,
      ultimoEpg: ultimoEpg ?? this.ultimoEpg,
      totalCanais: totalCanais ?? this.totalCanais,
      totalFilmes: totalFilmes ?? this.totalFilmes,
      totalSeries: totalSeries ?? this.totalSeries,
      ignoradas: ignoradas ?? this.ignoradas,
      epgUrl: epgUrl ?? this.epgUrl,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (ultimaAtualizacao.present) {
      map['ultima_atualizacao'] = Variable<int>(ultimaAtualizacao.value);
    }
    if (ultimoEpg.present) {
      map['ultimo_epg'] = Variable<int>(ultimoEpg.value);
    }
    if (totalCanais.present) {
      map['total_canais'] = Variable<int>(totalCanais.value);
    }
    if (totalFilmes.present) {
      map['total_filmes'] = Variable<int>(totalFilmes.value);
    }
    if (totalSeries.present) {
      map['total_series'] = Variable<int>(totalSeries.value);
    }
    if (ignoradas.present) {
      map['ignoradas'] = Variable<int>(ignoradas.value);
    }
    if (epgUrl.present) {
      map['epg_url'] = Variable<String>(epgUrl.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncInfoCompanion(')
          ..write('listaId: $listaId, ')
          ..write('ultimaAtualizacao: $ultimaAtualizacao, ')
          ..write('ultimoEpg: $ultimoEpg, ')
          ..write('totalCanais: $totalCanais, ')
          ..write('totalFilmes: $totalFilmes, ')
          ..write('totalSeries: $totalSeries, ')
          ..write('ignoradas: $ignoradas, ')
          ..write('epgUrl: $epgUrl, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MarcacoesTable extends Marcacoes
    with TableInfo<$MarcacoesTable, MarcacaoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MarcacoesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chaveMeta = const VerificationMeta('chave');
  @override
  late final GeneratedColumn<String> chave = GeneratedColumn<String>(
    'chave',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tipoMeta = const VerificationMeta('tipo');
  @override
  late final GeneratedColumn<String> tipo = GeneratedColumn<String>(
    'tipo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amostrasMeta = const VerificationMeta(
    'amostras',
  );
  @override
  late final GeneratedColumn<String> amostras = GeneratedColumn<String>(
    'amostras',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atualizadoEmMeta = const VerificationMeta(
    'atualizadoEm',
  );
  @override
  late final GeneratedColumn<int> atualizadoEm = GeneratedColumn<int>(
    'atualizado_em',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    listaId,
    chave,
    tipo,
    amostras,
    atualizadoEm,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'marcacoes';
  @override
  VerificationContext validateIntegrity(
    Insertable<MarcacaoRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('chave')) {
      context.handle(
        _chaveMeta,
        chave.isAcceptableOrUnknown(data['chave']!, _chaveMeta),
      );
    } else if (isInserting) {
      context.missing(_chaveMeta);
    }
    if (data.containsKey('tipo')) {
      context.handle(
        _tipoMeta,
        tipo.isAcceptableOrUnknown(data['tipo']!, _tipoMeta),
      );
    } else if (isInserting) {
      context.missing(_tipoMeta);
    }
    if (data.containsKey('amostras')) {
      context.handle(
        _amostrasMeta,
        amostras.isAcceptableOrUnknown(data['amostras']!, _amostrasMeta),
      );
    } else if (isInserting) {
      context.missing(_amostrasMeta);
    }
    if (data.containsKey('atualizado_em')) {
      context.handle(
        _atualizadoEmMeta,
        atualizadoEm.isAcceptableOrUnknown(
          data['atualizado_em']!,
          _atualizadoEmMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_atualizadoEmMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {listaId, chave, tipo};
  @override
  MarcacaoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MarcacaoRow(
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      chave: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chave'],
      )!,
      tipo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipo'],
      )!,
      amostras: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}amostras'],
      )!,
      atualizadoEm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}atualizado_em'],
      )!,
    );
  }

  @override
  $MarcacoesTable createAlias(String alias) {
    return $MarcacoesTable(attachedDatabase, alias);
  }
}

class MarcacaoRow extends DataClass implements Insertable<MarcacaoRow> {
  final String listaId;

  /// `serie:<id>` ou `filmes` (créditos dos filmes da lista).
  final String chave;

  /// abertura | resumo | creditos
  final String tipo;
  final String amostras;
  final int atualizadoEm;
  const MarcacaoRow({
    required this.listaId,
    required this.chave,
    required this.tipo,
    required this.amostras,
    required this.atualizadoEm,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['lista_id'] = Variable<String>(listaId);
    map['chave'] = Variable<String>(chave);
    map['tipo'] = Variable<String>(tipo);
    map['amostras'] = Variable<String>(amostras);
    map['atualizado_em'] = Variable<int>(atualizadoEm);
    return map;
  }

  MarcacoesCompanion toCompanion(bool nullToAbsent) {
    return MarcacoesCompanion(
      listaId: Value(listaId),
      chave: Value(chave),
      tipo: Value(tipo),
      amostras: Value(amostras),
      atualizadoEm: Value(atualizadoEm),
    );
  }

  factory MarcacaoRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MarcacaoRow(
      listaId: serializer.fromJson<String>(json['listaId']),
      chave: serializer.fromJson<String>(json['chave']),
      tipo: serializer.fromJson<String>(json['tipo']),
      amostras: serializer.fromJson<String>(json['amostras']),
      atualizadoEm: serializer.fromJson<int>(json['atualizadoEm']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'listaId': serializer.toJson<String>(listaId),
      'chave': serializer.toJson<String>(chave),
      'tipo': serializer.toJson<String>(tipo),
      'amostras': serializer.toJson<String>(amostras),
      'atualizadoEm': serializer.toJson<int>(atualizadoEm),
    };
  }

  MarcacaoRow copyWith({
    String? listaId,
    String? chave,
    String? tipo,
    String? amostras,
    int? atualizadoEm,
  }) => MarcacaoRow(
    listaId: listaId ?? this.listaId,
    chave: chave ?? this.chave,
    tipo: tipo ?? this.tipo,
    amostras: amostras ?? this.amostras,
    atualizadoEm: atualizadoEm ?? this.atualizadoEm,
  );
  MarcacaoRow copyWithCompanion(MarcacoesCompanion data) {
    return MarcacaoRow(
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      chave: data.chave.present ? data.chave.value : this.chave,
      tipo: data.tipo.present ? data.tipo.value : this.tipo,
      amostras: data.amostras.present ? data.amostras.value : this.amostras,
      atualizadoEm: data.atualizadoEm.present
          ? data.atualizadoEm.value
          : this.atualizadoEm,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MarcacaoRow(')
          ..write('listaId: $listaId, ')
          ..write('chave: $chave, ')
          ..write('tipo: $tipo, ')
          ..write('amostras: $amostras, ')
          ..write('atualizadoEm: $atualizadoEm')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(listaId, chave, tipo, amostras, atualizadoEm);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MarcacaoRow &&
          other.listaId == this.listaId &&
          other.chave == this.chave &&
          other.tipo == this.tipo &&
          other.amostras == this.amostras &&
          other.atualizadoEm == this.atualizadoEm);
}

class MarcacoesCompanion extends UpdateCompanion<MarcacaoRow> {
  final Value<String> listaId;
  final Value<String> chave;
  final Value<String> tipo;
  final Value<String> amostras;
  final Value<int> atualizadoEm;
  final Value<int> rowid;
  const MarcacoesCompanion({
    this.listaId = const Value.absent(),
    this.chave = const Value.absent(),
    this.tipo = const Value.absent(),
    this.amostras = const Value.absent(),
    this.atualizadoEm = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MarcacoesCompanion.insert({
    required String listaId,
    required String chave,
    required String tipo,
    required String amostras,
    required int atualizadoEm,
    this.rowid = const Value.absent(),
  }) : listaId = Value(listaId),
       chave = Value(chave),
       tipo = Value(tipo),
       amostras = Value(amostras),
       atualizadoEm = Value(atualizadoEm);
  static Insertable<MarcacaoRow> custom({
    Expression<String>? listaId,
    Expression<String>? chave,
    Expression<String>? tipo,
    Expression<String>? amostras,
    Expression<int>? atualizadoEm,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (listaId != null) 'lista_id': listaId,
      if (chave != null) 'chave': chave,
      if (tipo != null) 'tipo': tipo,
      if (amostras != null) 'amostras': amostras,
      if (atualizadoEm != null) 'atualizado_em': atualizadoEm,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MarcacoesCompanion copyWith({
    Value<String>? listaId,
    Value<String>? chave,
    Value<String>? tipo,
    Value<String>? amostras,
    Value<int>? atualizadoEm,
    Value<int>? rowid,
  }) {
    return MarcacoesCompanion(
      listaId: listaId ?? this.listaId,
      chave: chave ?? this.chave,
      tipo: tipo ?? this.tipo,
      amostras: amostras ?? this.amostras,
      atualizadoEm: atualizadoEm ?? this.atualizadoEm,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (chave.present) {
      map['chave'] = Variable<String>(chave.value);
    }
    if (tipo.present) {
      map['tipo'] = Variable<String>(tipo.value);
    }
    if (amostras.present) {
      map['amostras'] = Variable<String>(amostras.value);
    }
    if (atualizadoEm.present) {
      map['atualizado_em'] = Variable<int>(atualizadoEm.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MarcacoesCompanion(')
          ..write('listaId: $listaId, ')
          ..write('chave: $chave, ')
          ..write('tipo: $tipo, ')
          ..write('amostras: $amostras, ')
          ..write('atualizadoEm: $atualizadoEm, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReferenciasItensTable extends ReferenciasItens
    with TableInfo<$ReferenciasItensTable, ReferenciaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReferenciasItensTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _listaIdMeta = const VerificationMeta(
    'listaId',
  );
  @override
  late final GeneratedColumn<String> listaId = GeneratedColumn<String>(
    'lista_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tipoMeta = const VerificationMeta('tipo');
  @override
  late final GeneratedColumn<String> tipo = GeneratedColumn<String>(
    'tipo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extIdMeta = const VerificationMeta('extId');
  @override
  late final GeneratedColumn<String> extId = GeneratedColumn<String>(
    'ext_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeMeta = const VerificationMeta('nome');
  @override
  late final GeneratedColumn<String> nome = GeneratedColumn<String>(
    'nome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _anoMeta = const VerificationMeta('ano');
  @override
  late final GeneratedColumn<int> ano = GeneratedColumn<int>(
    'ano',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [listaId, tipo, extId, nome, ano];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'referencias_itens';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReferenciaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('lista_id')) {
      context.handle(
        _listaIdMeta,
        listaId.isAcceptableOrUnknown(data['lista_id']!, _listaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_listaIdMeta);
    }
    if (data.containsKey('tipo')) {
      context.handle(
        _tipoMeta,
        tipo.isAcceptableOrUnknown(data['tipo']!, _tipoMeta),
      );
    } else if (isInserting) {
      context.missing(_tipoMeta);
    }
    if (data.containsKey('ext_id')) {
      context.handle(
        _extIdMeta,
        extId.isAcceptableOrUnknown(data['ext_id']!, _extIdMeta),
      );
    } else if (isInserting) {
      context.missing(_extIdMeta);
    }
    if (data.containsKey('nome')) {
      context.handle(
        _nomeMeta,
        nome.isAcceptableOrUnknown(data['nome']!, _nomeMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeMeta);
    }
    if (data.containsKey('ano')) {
      context.handle(
        _anoMeta,
        ano.isAcceptableOrUnknown(data['ano']!, _anoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {listaId, tipo, extId};
  @override
  ReferenciaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReferenciaRow(
      listaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lista_id'],
      )!,
      tipo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipo'],
      )!,
      extId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext_id'],
      )!,
      nome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome'],
      )!,
      ano: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ano'],
      ),
    );
  }

  @override
  $ReferenciasItensTable createAlias(String alias) {
    return $ReferenciasItensTable(attachedDatabase, alias);
  }
}

class ReferenciaRow extends DataClass implements Insertable<ReferenciaRow> {
  /// `<listaId>#antiga-<momento>`
  final String listaId;
  final String tipo;
  final String extId;
  final String nome;
  final int? ano;
  const ReferenciaRow({
    required this.listaId,
    required this.tipo,
    required this.extId,
    required this.nome,
    this.ano,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['lista_id'] = Variable<String>(listaId);
    map['tipo'] = Variable<String>(tipo);
    map['ext_id'] = Variable<String>(extId);
    map['nome'] = Variable<String>(nome);
    if (!nullToAbsent || ano != null) {
      map['ano'] = Variable<int>(ano);
    }
    return map;
  }

  ReferenciasItensCompanion toCompanion(bool nullToAbsent) {
    return ReferenciasItensCompanion(
      listaId: Value(listaId),
      tipo: Value(tipo),
      extId: Value(extId),
      nome: Value(nome),
      ano: ano == null && nullToAbsent ? const Value.absent() : Value(ano),
    );
  }

  factory ReferenciaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReferenciaRow(
      listaId: serializer.fromJson<String>(json['listaId']),
      tipo: serializer.fromJson<String>(json['tipo']),
      extId: serializer.fromJson<String>(json['extId']),
      nome: serializer.fromJson<String>(json['nome']),
      ano: serializer.fromJson<int?>(json['ano']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'listaId': serializer.toJson<String>(listaId),
      'tipo': serializer.toJson<String>(tipo),
      'extId': serializer.toJson<String>(extId),
      'nome': serializer.toJson<String>(nome),
      'ano': serializer.toJson<int?>(ano),
    };
  }

  ReferenciaRow copyWith({
    String? listaId,
    String? tipo,
    String? extId,
    String? nome,
    Value<int?> ano = const Value.absent(),
  }) => ReferenciaRow(
    listaId: listaId ?? this.listaId,
    tipo: tipo ?? this.tipo,
    extId: extId ?? this.extId,
    nome: nome ?? this.nome,
    ano: ano.present ? ano.value : this.ano,
  );
  ReferenciaRow copyWithCompanion(ReferenciasItensCompanion data) {
    return ReferenciaRow(
      listaId: data.listaId.present ? data.listaId.value : this.listaId,
      tipo: data.tipo.present ? data.tipo.value : this.tipo,
      extId: data.extId.present ? data.extId.value : this.extId,
      nome: data.nome.present ? data.nome.value : this.nome,
      ano: data.ano.present ? data.ano.value : this.ano,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReferenciaRow(')
          ..write('listaId: $listaId, ')
          ..write('tipo: $tipo, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('ano: $ano')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(listaId, tipo, extId, nome, ano);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReferenciaRow &&
          other.listaId == this.listaId &&
          other.tipo == this.tipo &&
          other.extId == this.extId &&
          other.nome == this.nome &&
          other.ano == this.ano);
}

class ReferenciasItensCompanion extends UpdateCompanion<ReferenciaRow> {
  final Value<String> listaId;
  final Value<String> tipo;
  final Value<String> extId;
  final Value<String> nome;
  final Value<int?> ano;
  final Value<int> rowid;
  const ReferenciasItensCompanion({
    this.listaId = const Value.absent(),
    this.tipo = const Value.absent(),
    this.extId = const Value.absent(),
    this.nome = const Value.absent(),
    this.ano = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReferenciasItensCompanion.insert({
    required String listaId,
    required String tipo,
    required String extId,
    required String nome,
    this.ano = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : listaId = Value(listaId),
       tipo = Value(tipo),
       extId = Value(extId),
       nome = Value(nome);
  static Insertable<ReferenciaRow> custom({
    Expression<String>? listaId,
    Expression<String>? tipo,
    Expression<String>? extId,
    Expression<String>? nome,
    Expression<int>? ano,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (listaId != null) 'lista_id': listaId,
      if (tipo != null) 'tipo': tipo,
      if (extId != null) 'ext_id': extId,
      if (nome != null) 'nome': nome,
      if (ano != null) 'ano': ano,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReferenciasItensCompanion copyWith({
    Value<String>? listaId,
    Value<String>? tipo,
    Value<String>? extId,
    Value<String>? nome,
    Value<int?>? ano,
    Value<int>? rowid,
  }) {
    return ReferenciasItensCompanion(
      listaId: listaId ?? this.listaId,
      tipo: tipo ?? this.tipo,
      extId: extId ?? this.extId,
      nome: nome ?? this.nome,
      ano: ano ?? this.ano,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (listaId.present) {
      map['lista_id'] = Variable<String>(listaId.value);
    }
    if (tipo.present) {
      map['tipo'] = Variable<String>(tipo.value);
    }
    if (extId.present) {
      map['ext_id'] = Variable<String>(extId.value);
    }
    if (nome.present) {
      map['nome'] = Variable<String>(nome.value);
    }
    if (ano.present) {
      map['ano'] = Variable<int>(ano.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReferenciasItensCompanion(')
          ..write('listaId: $listaId, ')
          ..write('tipo: $tipo, ')
          ..write('extId: $extId, ')
          ..write('nome: $nome, ')
          ..write('ano: $ano, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CategoriasTable categorias = $CategoriasTable(this);
  late final $CanaisTable canais = $CanaisTable(this);
  late final $FilmesTable filmes = $FilmesTable(this);
  late final $SeriesTable series = $SeriesTable(this);
  late final $EpisodiosTable episodios = $EpisodiosTable(this);
  late final $ProgramasEpgTable programasEpg = $ProgramasEpgTable(this);
  late final $ProgressosTable progressos = $ProgressosTable(this);
  late final $FavoritosTable favoritos = $FavoritosTable(this);
  late final $CanaisRecentesTable canaisRecentes = $CanaisRecentesTable(this);
  late final $SyncInfoTable syncInfo = $SyncInfoTable(this);
  late final $MarcacoesTable marcacoes = $MarcacoesTable(this);
  late final $ReferenciasItensTable referenciasItens = $ReferenciasItensTable(
    this,
  );
  late final Index idxCategoriasListaTipo = Index(
    'idx_categorias_lista_tipo',
    'CREATE INDEX idx_categorias_lista_tipo ON categorias (lista_id, tipo)',
  );
  late final Index idxCanaisCategoria = Index(
    'idx_canais_categoria',
    'CREATE INDEX idx_canais_categoria ON canais (lista_id, categoria_id, ordem)',
  );
  late final Index idxCanaisNome = Index(
    'idx_canais_nome',
    'CREATE INDEX idx_canais_nome ON canais (lista_id, nome_norm)',
  );
  late final Index idxCanaisExt = Index(
    'idx_canais_ext',
    'CREATE INDEX idx_canais_ext ON canais (lista_id, ext_id)',
  );
  late final Index idxCanaisNumero = Index(
    'idx_canais_numero',
    'CREATE INDEX idx_canais_numero ON canais (lista_id, numero)',
  );
  late final Index idxFilmesCategoria = Index(
    'idx_filmes_categoria',
    'CREATE INDEX idx_filmes_categoria ON filmes (lista_id, categoria_id, ordem)',
  );
  late final Index idxFilmesNome = Index(
    'idx_filmes_nome',
    'CREATE INDEX idx_filmes_nome ON filmes (lista_id, nome_norm)',
  );
  late final Index idxFilmesExt = Index(
    'idx_filmes_ext',
    'CREATE INDEX idx_filmes_ext ON filmes (lista_id, ext_id)',
  );
  late final Index idxFilmesAdicionado = Index(
    'idx_filmes_adicionado',
    'CREATE INDEX idx_filmes_adicionado ON filmes (lista_id, adicionado_em)',
  );
  late final Index idxSeriesCategoria = Index(
    'idx_series_categoria',
    'CREATE INDEX idx_series_categoria ON series (lista_id, categoria_id, ordem)',
  );
  late final Index idxSeriesNome = Index(
    'idx_series_nome',
    'CREATE INDEX idx_series_nome ON series (lista_id, nome_norm)',
  );
  late final Index idxSeriesExt = Index(
    'idx_series_ext',
    'CREATE INDEX idx_series_ext ON series (lista_id, ext_id)',
  );
  late final Index idxSeriesAdicionado = Index(
    'idx_series_adicionado',
    'CREATE INDEX idx_series_adicionado ON series (lista_id, adicionado_em)',
  );
  late final Index idxEpisodiosSerie = Index(
    'idx_episodios_serie',
    'CREATE INDEX idx_episodios_serie ON episodios (lista_id, serie_ext_id)',
  );
  late final Index idxEpgCanal = Index(
    'idx_epg_canal',
    'CREATE INDEX idx_epg_canal ON programas_epg (lista_id, canal_chave, inicio)',
  );
  late final Index idxEpgFim = Index(
    'idx_epg_fim',
    'CREATE INDEX idx_epg_fim ON programas_epg (lista_id, fim)',
  );
  late final Index idxProgressoData = Index(
    'idx_progresso_data',
    'CREATE INDEX idx_progresso_data ON progressos (lista_id, atualizado_em)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    categorias,
    canais,
    filmes,
    series,
    episodios,
    programasEpg,
    progressos,
    favoritos,
    canaisRecentes,
    syncInfo,
    marcacoes,
    referenciasItens,
    idxCategoriasListaTipo,
    idxCanaisCategoria,
    idxCanaisNome,
    idxCanaisExt,
    idxCanaisNumero,
    idxFilmesCategoria,
    idxFilmesNome,
    idxFilmesExt,
    idxFilmesAdicionado,
    idxSeriesCategoria,
    idxSeriesNome,
    idxSeriesExt,
    idxSeriesAdicionado,
    idxEpisodiosSerie,
    idxEpgCanal,
    idxEpgFim,
    idxProgressoData,
  ];
}

typedef $$CategoriasTableCreateCompanionBuilder =
    CategoriasCompanion Function({
      Value<int> id,
      required String listaId,
      required String tipo,
      required String extId,
      required String nome,
      Value<int> ordem,
      Value<bool> adulto,
    });
typedef $$CategoriasTableUpdateCompanionBuilder =
    CategoriasCompanion Function({
      Value<int> id,
      Value<String> listaId,
      Value<String> tipo,
      Value<String> extId,
      Value<String> nome,
      Value<int> ordem,
      Value<bool> adulto,
    });

class $$CategoriasTableFilterComposer
    extends Composer<_$AppDatabase, $CategoriasTable> {
  $$CategoriasTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ordem => $composableBuilder(
    column: $table.ordem,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get adulto => $composableBuilder(
    column: $table.adulto,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CategoriasTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoriasTable> {
  $$CategoriasTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordem => $composableBuilder(
    column: $table.ordem,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get adulto => $composableBuilder(
    column: $table.adulto,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriasTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoriasTable> {
  $$CategoriasTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get tipo =>
      $composableBuilder(column: $table.tipo, builder: (column) => column);

  GeneratedColumn<String> get extId =>
      $composableBuilder(column: $table.extId, builder: (column) => column);

  GeneratedColumn<String> get nome =>
      $composableBuilder(column: $table.nome, builder: (column) => column);

  GeneratedColumn<int> get ordem =>
      $composableBuilder(column: $table.ordem, builder: (column) => column);

  GeneratedColumn<bool> get adulto =>
      $composableBuilder(column: $table.adulto, builder: (column) => column);
}

class $$CategoriasTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoriasTable,
          CategoriaRow,
          $$CategoriasTableFilterComposer,
          $$CategoriasTableOrderingComposer,
          $$CategoriasTableAnnotationComposer,
          $$CategoriasTableCreateCompanionBuilder,
          $$CategoriasTableUpdateCompanionBuilder,
          (
            CategoriaRow,
            BaseReferences<_$AppDatabase, $CategoriasTable, CategoriaRow>,
          ),
          CategoriaRow,
          PrefetchHooks Function()
        > {
  $$CategoriasTableTableManager(_$AppDatabase db, $CategoriasTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriasTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriasTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriasTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> listaId = const Value.absent(),
                Value<String> tipo = const Value.absent(),
                Value<String> extId = const Value.absent(),
                Value<String> nome = const Value.absent(),
                Value<int> ordem = const Value.absent(),
                Value<bool> adulto = const Value.absent(),
              }) => CategoriasCompanion(
                id: id,
                listaId: listaId,
                tipo: tipo,
                extId: extId,
                nome: nome,
                ordem: ordem,
                adulto: adulto,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String listaId,
                required String tipo,
                required String extId,
                required String nome,
                Value<int> ordem = const Value.absent(),
                Value<bool> adulto = const Value.absent(),
              }) => CategoriasCompanion.insert(
                id: id,
                listaId: listaId,
                tipo: tipo,
                extId: extId,
                nome: nome,
                ordem: ordem,
                adulto: adulto,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CategoriasTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoriasTable,
      CategoriaRow,
      $$CategoriasTableFilterComposer,
      $$CategoriasTableOrderingComposer,
      $$CategoriasTableAnnotationComposer,
      $$CategoriasTableCreateCompanionBuilder,
      $$CategoriasTableUpdateCompanionBuilder,
      (
        CategoriaRow,
        BaseReferences<_$AppDatabase, $CategoriasTable, CategoriaRow>,
      ),
      CategoriaRow,
      PrefetchHooks Function()
    >;
typedef $$CanaisTableCreateCompanionBuilder =
    CanaisCompanion Function({
      Value<int> id,
      required String listaId,
      required String extId,
      required String nome,
      required String nomeNorm,
      Value<int?> numero,
      Value<String?> logo,
      required String categoriaId,
      Value<String?> epgId,
      Value<String?> epgChave,
      Value<String?> url,
      Value<String?> userAgent,
      Value<String?> referrer,
      Value<String?> catchup,
      Value<int> ordem,
    });
typedef $$CanaisTableUpdateCompanionBuilder =
    CanaisCompanion Function({
      Value<int> id,
      Value<String> listaId,
      Value<String> extId,
      Value<String> nome,
      Value<String> nomeNorm,
      Value<int?> numero,
      Value<String?> logo,
      Value<String> categoriaId,
      Value<String?> epgId,
      Value<String?> epgChave,
      Value<String?> url,
      Value<String?> userAgent,
      Value<String?> referrer,
      Value<String?> catchup,
      Value<int> ordem,
    });

class $$CanaisTableFilterComposer
    extends Composer<_$AppDatabase, $CanaisTable> {
  $$CanaisTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nomeNorm => $composableBuilder(
    column: $table.nomeNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get numero => $composableBuilder(
    column: $table.numero,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get logo => $composableBuilder(
    column: $table.logo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get epgId => $composableBuilder(
    column: $table.epgId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get epgChave => $composableBuilder(
    column: $table.epgChave,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userAgent => $composableBuilder(
    column: $table.userAgent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get referrer => $composableBuilder(
    column: $table.referrer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catchup => $composableBuilder(
    column: $table.catchup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ordem => $composableBuilder(
    column: $table.ordem,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CanaisTableOrderingComposer
    extends Composer<_$AppDatabase, $CanaisTable> {
  $$CanaisTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nomeNorm => $composableBuilder(
    column: $table.nomeNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get numero => $composableBuilder(
    column: $table.numero,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get logo => $composableBuilder(
    column: $table.logo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get epgId => $composableBuilder(
    column: $table.epgId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get epgChave => $composableBuilder(
    column: $table.epgChave,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userAgent => $composableBuilder(
    column: $table.userAgent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get referrer => $composableBuilder(
    column: $table.referrer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catchup => $composableBuilder(
    column: $table.catchup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordem => $composableBuilder(
    column: $table.ordem,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CanaisTableAnnotationComposer
    extends Composer<_$AppDatabase, $CanaisTable> {
  $$CanaisTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get extId =>
      $composableBuilder(column: $table.extId, builder: (column) => column);

  GeneratedColumn<String> get nome =>
      $composableBuilder(column: $table.nome, builder: (column) => column);

  GeneratedColumn<String> get nomeNorm =>
      $composableBuilder(column: $table.nomeNorm, builder: (column) => column);

  GeneratedColumn<int> get numero =>
      $composableBuilder(column: $table.numero, builder: (column) => column);

  GeneratedColumn<String> get logo =>
      $composableBuilder(column: $table.logo, builder: (column) => column);

  GeneratedColumn<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get epgId =>
      $composableBuilder(column: $table.epgId, builder: (column) => column);

  GeneratedColumn<String> get epgChave =>
      $composableBuilder(column: $table.epgChave, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get userAgent =>
      $composableBuilder(column: $table.userAgent, builder: (column) => column);

  GeneratedColumn<String> get referrer =>
      $composableBuilder(column: $table.referrer, builder: (column) => column);

  GeneratedColumn<String> get catchup =>
      $composableBuilder(column: $table.catchup, builder: (column) => column);

  GeneratedColumn<int> get ordem =>
      $composableBuilder(column: $table.ordem, builder: (column) => column);
}

class $$CanaisTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CanaisTable,
          CanalRow,
          $$CanaisTableFilterComposer,
          $$CanaisTableOrderingComposer,
          $$CanaisTableAnnotationComposer,
          $$CanaisTableCreateCompanionBuilder,
          $$CanaisTableUpdateCompanionBuilder,
          (CanalRow, BaseReferences<_$AppDatabase, $CanaisTable, CanalRow>),
          CanalRow,
          PrefetchHooks Function()
        > {
  $$CanaisTableTableManager(_$AppDatabase db, $CanaisTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CanaisTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CanaisTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CanaisTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> listaId = const Value.absent(),
                Value<String> extId = const Value.absent(),
                Value<String> nome = const Value.absent(),
                Value<String> nomeNorm = const Value.absent(),
                Value<int?> numero = const Value.absent(),
                Value<String?> logo = const Value.absent(),
                Value<String> categoriaId = const Value.absent(),
                Value<String?> epgId = const Value.absent(),
                Value<String?> epgChave = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<String?> userAgent = const Value.absent(),
                Value<String?> referrer = const Value.absent(),
                Value<String?> catchup = const Value.absent(),
                Value<int> ordem = const Value.absent(),
              }) => CanaisCompanion(
                id: id,
                listaId: listaId,
                extId: extId,
                nome: nome,
                nomeNorm: nomeNorm,
                numero: numero,
                logo: logo,
                categoriaId: categoriaId,
                epgId: epgId,
                epgChave: epgChave,
                url: url,
                userAgent: userAgent,
                referrer: referrer,
                catchup: catchup,
                ordem: ordem,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String listaId,
                required String extId,
                required String nome,
                required String nomeNorm,
                Value<int?> numero = const Value.absent(),
                Value<String?> logo = const Value.absent(),
                required String categoriaId,
                Value<String?> epgId = const Value.absent(),
                Value<String?> epgChave = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<String?> userAgent = const Value.absent(),
                Value<String?> referrer = const Value.absent(),
                Value<String?> catchup = const Value.absent(),
                Value<int> ordem = const Value.absent(),
              }) => CanaisCompanion.insert(
                id: id,
                listaId: listaId,
                extId: extId,
                nome: nome,
                nomeNorm: nomeNorm,
                numero: numero,
                logo: logo,
                categoriaId: categoriaId,
                epgId: epgId,
                epgChave: epgChave,
                url: url,
                userAgent: userAgent,
                referrer: referrer,
                catchup: catchup,
                ordem: ordem,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CanaisTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CanaisTable,
      CanalRow,
      $$CanaisTableFilterComposer,
      $$CanaisTableOrderingComposer,
      $$CanaisTableAnnotationComposer,
      $$CanaisTableCreateCompanionBuilder,
      $$CanaisTableUpdateCompanionBuilder,
      (CanalRow, BaseReferences<_$AppDatabase, $CanaisTable, CanalRow>),
      CanalRow,
      PrefetchHooks Function()
    >;
typedef $$FilmesTableCreateCompanionBuilder =
    FilmesCompanion Function({
      Value<int> id,
      required String listaId,
      required String extId,
      required String nome,
      required String nomeNorm,
      Value<String?> capa,
      required String categoriaId,
      Value<double?> nota,
      Value<int?> ano,
      Value<String?> extensao,
      Value<String?> url,
      Value<int?> adicionadoEm,
      Value<int> ordem,
    });
typedef $$FilmesTableUpdateCompanionBuilder =
    FilmesCompanion Function({
      Value<int> id,
      Value<String> listaId,
      Value<String> extId,
      Value<String> nome,
      Value<String> nomeNorm,
      Value<String?> capa,
      Value<String> categoriaId,
      Value<double?> nota,
      Value<int?> ano,
      Value<String?> extensao,
      Value<String?> url,
      Value<int?> adicionadoEm,
      Value<int> ordem,
    });

class $$FilmesTableFilterComposer
    extends Composer<_$AppDatabase, $FilmesTable> {
  $$FilmesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nomeNorm => $composableBuilder(
    column: $table.nomeNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get capa => $composableBuilder(
    column: $table.capa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ano => $composableBuilder(
    column: $table.ano,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extensao => $composableBuilder(
    column: $table.extensao,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ordem => $composableBuilder(
    column: $table.ordem,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FilmesTableOrderingComposer
    extends Composer<_$AppDatabase, $FilmesTable> {
  $$FilmesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nomeNorm => $composableBuilder(
    column: $table.nomeNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get capa => $composableBuilder(
    column: $table.capa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ano => $composableBuilder(
    column: $table.ano,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extensao => $composableBuilder(
    column: $table.extensao,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordem => $composableBuilder(
    column: $table.ordem,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FilmesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FilmesTable> {
  $$FilmesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get extId =>
      $composableBuilder(column: $table.extId, builder: (column) => column);

  GeneratedColumn<String> get nome =>
      $composableBuilder(column: $table.nome, builder: (column) => column);

  GeneratedColumn<String> get nomeNorm =>
      $composableBuilder(column: $table.nomeNorm, builder: (column) => column);

  GeneratedColumn<String> get capa =>
      $composableBuilder(column: $table.capa, builder: (column) => column);

  GeneratedColumn<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => column,
  );

  GeneratedColumn<double> get nota =>
      $composableBuilder(column: $table.nota, builder: (column) => column);

  GeneratedColumn<int> get ano =>
      $composableBuilder(column: $table.ano, builder: (column) => column);

  GeneratedColumn<String> get extensao =>
      $composableBuilder(column: $table.extensao, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ordem =>
      $composableBuilder(column: $table.ordem, builder: (column) => column);
}

class $$FilmesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FilmesTable,
          FilmeRow,
          $$FilmesTableFilterComposer,
          $$FilmesTableOrderingComposer,
          $$FilmesTableAnnotationComposer,
          $$FilmesTableCreateCompanionBuilder,
          $$FilmesTableUpdateCompanionBuilder,
          (FilmeRow, BaseReferences<_$AppDatabase, $FilmesTable, FilmeRow>),
          FilmeRow,
          PrefetchHooks Function()
        > {
  $$FilmesTableTableManager(_$AppDatabase db, $FilmesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FilmesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FilmesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FilmesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> listaId = const Value.absent(),
                Value<String> extId = const Value.absent(),
                Value<String> nome = const Value.absent(),
                Value<String> nomeNorm = const Value.absent(),
                Value<String?> capa = const Value.absent(),
                Value<String> categoriaId = const Value.absent(),
                Value<double?> nota = const Value.absent(),
                Value<int?> ano = const Value.absent(),
                Value<String?> extensao = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<int?> adicionadoEm = const Value.absent(),
                Value<int> ordem = const Value.absent(),
              }) => FilmesCompanion(
                id: id,
                listaId: listaId,
                extId: extId,
                nome: nome,
                nomeNorm: nomeNorm,
                capa: capa,
                categoriaId: categoriaId,
                nota: nota,
                ano: ano,
                extensao: extensao,
                url: url,
                adicionadoEm: adicionadoEm,
                ordem: ordem,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String listaId,
                required String extId,
                required String nome,
                required String nomeNorm,
                Value<String?> capa = const Value.absent(),
                required String categoriaId,
                Value<double?> nota = const Value.absent(),
                Value<int?> ano = const Value.absent(),
                Value<String?> extensao = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<int?> adicionadoEm = const Value.absent(),
                Value<int> ordem = const Value.absent(),
              }) => FilmesCompanion.insert(
                id: id,
                listaId: listaId,
                extId: extId,
                nome: nome,
                nomeNorm: nomeNorm,
                capa: capa,
                categoriaId: categoriaId,
                nota: nota,
                ano: ano,
                extensao: extensao,
                url: url,
                adicionadoEm: adicionadoEm,
                ordem: ordem,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FilmesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FilmesTable,
      FilmeRow,
      $$FilmesTableFilterComposer,
      $$FilmesTableOrderingComposer,
      $$FilmesTableAnnotationComposer,
      $$FilmesTableCreateCompanionBuilder,
      $$FilmesTableUpdateCompanionBuilder,
      (FilmeRow, BaseReferences<_$AppDatabase, $FilmesTable, FilmeRow>),
      FilmeRow,
      PrefetchHooks Function()
    >;
typedef $$SeriesTableCreateCompanionBuilder =
    SeriesCompanion Function({
      Value<int> id,
      required String listaId,
      required String extId,
      required String nome,
      required String nomeNorm,
      Value<String?> capa,
      required String categoriaId,
      Value<double?> nota,
      Value<int?> ano,
      Value<String?> sinopse,
      Value<int?> adicionadoEm,
      Value<int> ordem,
    });
typedef $$SeriesTableUpdateCompanionBuilder =
    SeriesCompanion Function({
      Value<int> id,
      Value<String> listaId,
      Value<String> extId,
      Value<String> nome,
      Value<String> nomeNorm,
      Value<String?> capa,
      Value<String> categoriaId,
      Value<double?> nota,
      Value<int?> ano,
      Value<String?> sinopse,
      Value<int?> adicionadoEm,
      Value<int> ordem,
    });

class $$SeriesTableFilterComposer
    extends Composer<_$AppDatabase, $SeriesTable> {
  $$SeriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nomeNorm => $composableBuilder(
    column: $table.nomeNorm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get capa => $composableBuilder(
    column: $table.capa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ano => $composableBuilder(
    column: $table.ano,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sinopse => $composableBuilder(
    column: $table.sinopse,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ordem => $composableBuilder(
    column: $table.ordem,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SeriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SeriesTable> {
  $$SeriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nomeNorm => $composableBuilder(
    column: $table.nomeNorm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get capa => $composableBuilder(
    column: $table.capa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ano => $composableBuilder(
    column: $table.ano,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sinopse => $composableBuilder(
    column: $table.sinopse,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordem => $composableBuilder(
    column: $table.ordem,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SeriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SeriesTable> {
  $$SeriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get extId =>
      $composableBuilder(column: $table.extId, builder: (column) => column);

  GeneratedColumn<String> get nome =>
      $composableBuilder(column: $table.nome, builder: (column) => column);

  GeneratedColumn<String> get nomeNorm =>
      $composableBuilder(column: $table.nomeNorm, builder: (column) => column);

  GeneratedColumn<String> get capa =>
      $composableBuilder(column: $table.capa, builder: (column) => column);

  GeneratedColumn<String> get categoriaId => $composableBuilder(
    column: $table.categoriaId,
    builder: (column) => column,
  );

  GeneratedColumn<double> get nota =>
      $composableBuilder(column: $table.nota, builder: (column) => column);

  GeneratedColumn<int> get ano =>
      $composableBuilder(column: $table.ano, builder: (column) => column);

  GeneratedColumn<String> get sinopse =>
      $composableBuilder(column: $table.sinopse, builder: (column) => column);

  GeneratedColumn<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ordem =>
      $composableBuilder(column: $table.ordem, builder: (column) => column);
}

class $$SeriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SeriesTable,
          SerieRow,
          $$SeriesTableFilterComposer,
          $$SeriesTableOrderingComposer,
          $$SeriesTableAnnotationComposer,
          $$SeriesTableCreateCompanionBuilder,
          $$SeriesTableUpdateCompanionBuilder,
          (SerieRow, BaseReferences<_$AppDatabase, $SeriesTable, SerieRow>),
          SerieRow,
          PrefetchHooks Function()
        > {
  $$SeriesTableTableManager(_$AppDatabase db, $SeriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SeriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SeriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SeriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> listaId = const Value.absent(),
                Value<String> extId = const Value.absent(),
                Value<String> nome = const Value.absent(),
                Value<String> nomeNorm = const Value.absent(),
                Value<String?> capa = const Value.absent(),
                Value<String> categoriaId = const Value.absent(),
                Value<double?> nota = const Value.absent(),
                Value<int?> ano = const Value.absent(),
                Value<String?> sinopse = const Value.absent(),
                Value<int?> adicionadoEm = const Value.absent(),
                Value<int> ordem = const Value.absent(),
              }) => SeriesCompanion(
                id: id,
                listaId: listaId,
                extId: extId,
                nome: nome,
                nomeNorm: nomeNorm,
                capa: capa,
                categoriaId: categoriaId,
                nota: nota,
                ano: ano,
                sinopse: sinopse,
                adicionadoEm: adicionadoEm,
                ordem: ordem,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String listaId,
                required String extId,
                required String nome,
                required String nomeNorm,
                Value<String?> capa = const Value.absent(),
                required String categoriaId,
                Value<double?> nota = const Value.absent(),
                Value<int?> ano = const Value.absent(),
                Value<String?> sinopse = const Value.absent(),
                Value<int?> adicionadoEm = const Value.absent(),
                Value<int> ordem = const Value.absent(),
              }) => SeriesCompanion.insert(
                id: id,
                listaId: listaId,
                extId: extId,
                nome: nome,
                nomeNorm: nomeNorm,
                capa: capa,
                categoriaId: categoriaId,
                nota: nota,
                ano: ano,
                sinopse: sinopse,
                adicionadoEm: adicionadoEm,
                ordem: ordem,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SeriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SeriesTable,
      SerieRow,
      $$SeriesTableFilterComposer,
      $$SeriesTableOrderingComposer,
      $$SeriesTableAnnotationComposer,
      $$SeriesTableCreateCompanionBuilder,
      $$SeriesTableUpdateCompanionBuilder,
      (SerieRow, BaseReferences<_$AppDatabase, $SeriesTable, SerieRow>),
      SerieRow,
      PrefetchHooks Function()
    >;
typedef $$EpisodiosTableCreateCompanionBuilder =
    EpisodiosCompanion Function({
      Value<int> id,
      required String listaId,
      required String serieExtId,
      required String extId,
      required int temporada,
      required int numero,
      required String titulo,
      Value<String?> url,
      Value<String?> capa,
      Value<String?> extensao,
      Value<int?> duracaoSeg,
    });
typedef $$EpisodiosTableUpdateCompanionBuilder =
    EpisodiosCompanion Function({
      Value<int> id,
      Value<String> listaId,
      Value<String> serieExtId,
      Value<String> extId,
      Value<int> temporada,
      Value<int> numero,
      Value<String> titulo,
      Value<String?> url,
      Value<String?> capa,
      Value<String?> extensao,
      Value<int?> duracaoSeg,
    });

class $$EpisodiosTableFilterComposer
    extends Composer<_$AppDatabase, $EpisodiosTable> {
  $$EpisodiosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serieExtId => $composableBuilder(
    column: $table.serieExtId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get temporada => $composableBuilder(
    column: $table.temporada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get numero => $composableBuilder(
    column: $table.numero,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titulo => $composableBuilder(
    column: $table.titulo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get capa => $composableBuilder(
    column: $table.capa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extensao => $composableBuilder(
    column: $table.extensao,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get duracaoSeg => $composableBuilder(
    column: $table.duracaoSeg,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EpisodiosTableOrderingComposer
    extends Composer<_$AppDatabase, $EpisodiosTable> {
  $$EpisodiosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serieExtId => $composableBuilder(
    column: $table.serieExtId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get temporada => $composableBuilder(
    column: $table.temporada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get numero => $composableBuilder(
    column: $table.numero,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titulo => $composableBuilder(
    column: $table.titulo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get capa => $composableBuilder(
    column: $table.capa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extensao => $composableBuilder(
    column: $table.extensao,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get duracaoSeg => $composableBuilder(
    column: $table.duracaoSeg,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EpisodiosTableAnnotationComposer
    extends Composer<_$AppDatabase, $EpisodiosTable> {
  $$EpisodiosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get serieExtId => $composableBuilder(
    column: $table.serieExtId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get extId =>
      $composableBuilder(column: $table.extId, builder: (column) => column);

  GeneratedColumn<int> get temporada =>
      $composableBuilder(column: $table.temporada, builder: (column) => column);

  GeneratedColumn<int> get numero =>
      $composableBuilder(column: $table.numero, builder: (column) => column);

  GeneratedColumn<String> get titulo =>
      $composableBuilder(column: $table.titulo, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get capa =>
      $composableBuilder(column: $table.capa, builder: (column) => column);

  GeneratedColumn<String> get extensao =>
      $composableBuilder(column: $table.extensao, builder: (column) => column);

  GeneratedColumn<int> get duracaoSeg => $composableBuilder(
    column: $table.duracaoSeg,
    builder: (column) => column,
  );
}

class $$EpisodiosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EpisodiosTable,
          EpisodioRow,
          $$EpisodiosTableFilterComposer,
          $$EpisodiosTableOrderingComposer,
          $$EpisodiosTableAnnotationComposer,
          $$EpisodiosTableCreateCompanionBuilder,
          $$EpisodiosTableUpdateCompanionBuilder,
          (
            EpisodioRow,
            BaseReferences<_$AppDatabase, $EpisodiosTable, EpisodioRow>,
          ),
          EpisodioRow,
          PrefetchHooks Function()
        > {
  $$EpisodiosTableTableManager(_$AppDatabase db, $EpisodiosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EpisodiosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EpisodiosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EpisodiosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> listaId = const Value.absent(),
                Value<String> serieExtId = const Value.absent(),
                Value<String> extId = const Value.absent(),
                Value<int> temporada = const Value.absent(),
                Value<int> numero = const Value.absent(),
                Value<String> titulo = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<String?> capa = const Value.absent(),
                Value<String?> extensao = const Value.absent(),
                Value<int?> duracaoSeg = const Value.absent(),
              }) => EpisodiosCompanion(
                id: id,
                listaId: listaId,
                serieExtId: serieExtId,
                extId: extId,
                temporada: temporada,
                numero: numero,
                titulo: titulo,
                url: url,
                capa: capa,
                extensao: extensao,
                duracaoSeg: duracaoSeg,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String listaId,
                required String serieExtId,
                required String extId,
                required int temporada,
                required int numero,
                required String titulo,
                Value<String?> url = const Value.absent(),
                Value<String?> capa = const Value.absent(),
                Value<String?> extensao = const Value.absent(),
                Value<int?> duracaoSeg = const Value.absent(),
              }) => EpisodiosCompanion.insert(
                id: id,
                listaId: listaId,
                serieExtId: serieExtId,
                extId: extId,
                temporada: temporada,
                numero: numero,
                titulo: titulo,
                url: url,
                capa: capa,
                extensao: extensao,
                duracaoSeg: duracaoSeg,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EpisodiosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EpisodiosTable,
      EpisodioRow,
      $$EpisodiosTableFilterComposer,
      $$EpisodiosTableOrderingComposer,
      $$EpisodiosTableAnnotationComposer,
      $$EpisodiosTableCreateCompanionBuilder,
      $$EpisodiosTableUpdateCompanionBuilder,
      (
        EpisodioRow,
        BaseReferences<_$AppDatabase, $EpisodiosTable, EpisodioRow>,
      ),
      EpisodioRow,
      PrefetchHooks Function()
    >;
typedef $$ProgramasEpgTableCreateCompanionBuilder =
    ProgramasEpgCompanion Function({
      Value<int> id,
      required String listaId,
      required String canalChave,
      required int inicio,
      required int fim,
      required String titulo,
      Value<String?> descricao,
    });
typedef $$ProgramasEpgTableUpdateCompanionBuilder =
    ProgramasEpgCompanion Function({
      Value<int> id,
      Value<String> listaId,
      Value<String> canalChave,
      Value<int> inicio,
      Value<int> fim,
      Value<String> titulo,
      Value<String?> descricao,
    });

class $$ProgramasEpgTableFilterComposer
    extends Composer<_$AppDatabase, $ProgramasEpgTable> {
  $$ProgramasEpgTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get canalChave => $composableBuilder(
    column: $table.canalChave,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get inicio => $composableBuilder(
    column: $table.inicio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fim => $composableBuilder(
    column: $table.fim,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titulo => $composableBuilder(
    column: $table.titulo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get descricao => $composableBuilder(
    column: $table.descricao,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProgramasEpgTableOrderingComposer
    extends Composer<_$AppDatabase, $ProgramasEpgTable> {
  $$ProgramasEpgTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get canalChave => $composableBuilder(
    column: $table.canalChave,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get inicio => $composableBuilder(
    column: $table.inicio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fim => $composableBuilder(
    column: $table.fim,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titulo => $composableBuilder(
    column: $table.titulo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get descricao => $composableBuilder(
    column: $table.descricao,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProgramasEpgTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProgramasEpgTable> {
  $$ProgramasEpgTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get canalChave => $composableBuilder(
    column: $table.canalChave,
    builder: (column) => column,
  );

  GeneratedColumn<int> get inicio =>
      $composableBuilder(column: $table.inicio, builder: (column) => column);

  GeneratedColumn<int> get fim =>
      $composableBuilder(column: $table.fim, builder: (column) => column);

  GeneratedColumn<String> get titulo =>
      $composableBuilder(column: $table.titulo, builder: (column) => column);

  GeneratedColumn<String> get descricao =>
      $composableBuilder(column: $table.descricao, builder: (column) => column);
}

class $$ProgramasEpgTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProgramasEpgTable,
          ProgramaRow,
          $$ProgramasEpgTableFilterComposer,
          $$ProgramasEpgTableOrderingComposer,
          $$ProgramasEpgTableAnnotationComposer,
          $$ProgramasEpgTableCreateCompanionBuilder,
          $$ProgramasEpgTableUpdateCompanionBuilder,
          (
            ProgramaRow,
            BaseReferences<_$AppDatabase, $ProgramasEpgTable, ProgramaRow>,
          ),
          ProgramaRow,
          PrefetchHooks Function()
        > {
  $$ProgramasEpgTableTableManager(_$AppDatabase db, $ProgramasEpgTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgramasEpgTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgramasEpgTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgramasEpgTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> listaId = const Value.absent(),
                Value<String> canalChave = const Value.absent(),
                Value<int> inicio = const Value.absent(),
                Value<int> fim = const Value.absent(),
                Value<String> titulo = const Value.absent(),
                Value<String?> descricao = const Value.absent(),
              }) => ProgramasEpgCompanion(
                id: id,
                listaId: listaId,
                canalChave: canalChave,
                inicio: inicio,
                fim: fim,
                titulo: titulo,
                descricao: descricao,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String listaId,
                required String canalChave,
                required int inicio,
                required int fim,
                required String titulo,
                Value<String?> descricao = const Value.absent(),
              }) => ProgramasEpgCompanion.insert(
                id: id,
                listaId: listaId,
                canalChave: canalChave,
                inicio: inicio,
                fim: fim,
                titulo: titulo,
                descricao: descricao,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProgramasEpgTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProgramasEpgTable,
      ProgramaRow,
      $$ProgramasEpgTableFilterComposer,
      $$ProgramasEpgTableOrderingComposer,
      $$ProgramasEpgTableAnnotationComposer,
      $$ProgramasEpgTableCreateCompanionBuilder,
      $$ProgramasEpgTableUpdateCompanionBuilder,
      (
        ProgramaRow,
        BaseReferences<_$AppDatabase, $ProgramasEpgTable, ProgramaRow>,
      ),
      ProgramaRow,
      PrefetchHooks Function()
    >;
typedef $$ProgressosTableCreateCompanionBuilder =
    ProgressosCompanion Function({
      required String listaId,
      required String chave,
      required String tipo,
      required String titulo,
      Value<String?> capa,
      Value<int> posicaoMs,
      Value<int> duracaoMs,
      Value<bool> concluido,
      required int atualizadoEm,
      Value<String?> extra,
      Value<int> rowid,
    });
typedef $$ProgressosTableUpdateCompanionBuilder =
    ProgressosCompanion Function({
      Value<String> listaId,
      Value<String> chave,
      Value<String> tipo,
      Value<String> titulo,
      Value<String?> capa,
      Value<int> posicaoMs,
      Value<int> duracaoMs,
      Value<bool> concluido,
      Value<int> atualizadoEm,
      Value<String?> extra,
      Value<int> rowid,
    });

class $$ProgressosTableFilterComposer
    extends Composer<_$AppDatabase, $ProgressosTable> {
  $$ProgressosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chave => $composableBuilder(
    column: $table.chave,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titulo => $composableBuilder(
    column: $table.titulo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get capa => $composableBuilder(
    column: $table.capa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get posicaoMs => $composableBuilder(
    column: $table.posicaoMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get duracaoMs => $composableBuilder(
    column: $table.duracaoMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get concluido => $composableBuilder(
    column: $table.concluido,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get atualizadoEm => $composableBuilder(
    column: $table.atualizadoEm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extra => $composableBuilder(
    column: $table.extra,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProgressosTableOrderingComposer
    extends Composer<_$AppDatabase, $ProgressosTable> {
  $$ProgressosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chave => $composableBuilder(
    column: $table.chave,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titulo => $composableBuilder(
    column: $table.titulo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get capa => $composableBuilder(
    column: $table.capa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get posicaoMs => $composableBuilder(
    column: $table.posicaoMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get duracaoMs => $composableBuilder(
    column: $table.duracaoMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get concluido => $composableBuilder(
    column: $table.concluido,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get atualizadoEm => $composableBuilder(
    column: $table.atualizadoEm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extra => $composableBuilder(
    column: $table.extra,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProgressosTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProgressosTable> {
  $$ProgressosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get chave =>
      $composableBuilder(column: $table.chave, builder: (column) => column);

  GeneratedColumn<String> get tipo =>
      $composableBuilder(column: $table.tipo, builder: (column) => column);

  GeneratedColumn<String> get titulo =>
      $composableBuilder(column: $table.titulo, builder: (column) => column);

  GeneratedColumn<String> get capa =>
      $composableBuilder(column: $table.capa, builder: (column) => column);

  GeneratedColumn<int> get posicaoMs =>
      $composableBuilder(column: $table.posicaoMs, builder: (column) => column);

  GeneratedColumn<int> get duracaoMs =>
      $composableBuilder(column: $table.duracaoMs, builder: (column) => column);

  GeneratedColumn<bool> get concluido =>
      $composableBuilder(column: $table.concluido, builder: (column) => column);

  GeneratedColumn<int> get atualizadoEm => $composableBuilder(
    column: $table.atualizadoEm,
    builder: (column) => column,
  );

  GeneratedColumn<String> get extra =>
      $composableBuilder(column: $table.extra, builder: (column) => column);
}

class $$ProgressosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProgressosTable,
          ProgressoRow,
          $$ProgressosTableFilterComposer,
          $$ProgressosTableOrderingComposer,
          $$ProgressosTableAnnotationComposer,
          $$ProgressosTableCreateCompanionBuilder,
          $$ProgressosTableUpdateCompanionBuilder,
          (
            ProgressoRow,
            BaseReferences<_$AppDatabase, $ProgressosTable, ProgressoRow>,
          ),
          ProgressoRow,
          PrefetchHooks Function()
        > {
  $$ProgressosTableTableManager(_$AppDatabase db, $ProgressosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgressosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgressosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgressosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> listaId = const Value.absent(),
                Value<String> chave = const Value.absent(),
                Value<String> tipo = const Value.absent(),
                Value<String> titulo = const Value.absent(),
                Value<String?> capa = const Value.absent(),
                Value<int> posicaoMs = const Value.absent(),
                Value<int> duracaoMs = const Value.absent(),
                Value<bool> concluido = const Value.absent(),
                Value<int> atualizadoEm = const Value.absent(),
                Value<String?> extra = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressosCompanion(
                listaId: listaId,
                chave: chave,
                tipo: tipo,
                titulo: titulo,
                capa: capa,
                posicaoMs: posicaoMs,
                duracaoMs: duracaoMs,
                concluido: concluido,
                atualizadoEm: atualizadoEm,
                extra: extra,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String listaId,
                required String chave,
                required String tipo,
                required String titulo,
                Value<String?> capa = const Value.absent(),
                Value<int> posicaoMs = const Value.absent(),
                Value<int> duracaoMs = const Value.absent(),
                Value<bool> concluido = const Value.absent(),
                required int atualizadoEm,
                Value<String?> extra = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressosCompanion.insert(
                listaId: listaId,
                chave: chave,
                tipo: tipo,
                titulo: titulo,
                capa: capa,
                posicaoMs: posicaoMs,
                duracaoMs: duracaoMs,
                concluido: concluido,
                atualizadoEm: atualizadoEm,
                extra: extra,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProgressosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProgressosTable,
      ProgressoRow,
      $$ProgressosTableFilterComposer,
      $$ProgressosTableOrderingComposer,
      $$ProgressosTableAnnotationComposer,
      $$ProgressosTableCreateCompanionBuilder,
      $$ProgressosTableUpdateCompanionBuilder,
      (
        ProgressoRow,
        BaseReferences<_$AppDatabase, $ProgressosTable, ProgressoRow>,
      ),
      ProgressoRow,
      PrefetchHooks Function()
    >;
typedef $$FavoritosTableCreateCompanionBuilder =
    FavoritosCompanion Function({
      required String listaId,
      required String tipo,
      required String extId,
      required int adicionadoEm,
      Value<int> rowid,
    });
typedef $$FavoritosTableUpdateCompanionBuilder =
    FavoritosCompanion Function({
      Value<String> listaId,
      Value<String> tipo,
      Value<String> extId,
      Value<int> adicionadoEm,
      Value<int> rowid,
    });

class $$FavoritosTableFilterComposer
    extends Composer<_$AppDatabase, $FavoritosTable> {
  $$FavoritosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FavoritosTableOrderingComposer
    extends Composer<_$AppDatabase, $FavoritosTable> {
  $$FavoritosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FavoritosTableAnnotationComposer
    extends Composer<_$AppDatabase, $FavoritosTable> {
  $$FavoritosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get tipo =>
      $composableBuilder(column: $table.tipo, builder: (column) => column);

  GeneratedColumn<String> get extId =>
      $composableBuilder(column: $table.extId, builder: (column) => column);

  GeneratedColumn<int> get adicionadoEm => $composableBuilder(
    column: $table.adicionadoEm,
    builder: (column) => column,
  );
}

class $$FavoritosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FavoritosTable,
          FavoritoRow,
          $$FavoritosTableFilterComposer,
          $$FavoritosTableOrderingComposer,
          $$FavoritosTableAnnotationComposer,
          $$FavoritosTableCreateCompanionBuilder,
          $$FavoritosTableUpdateCompanionBuilder,
          (
            FavoritoRow,
            BaseReferences<_$AppDatabase, $FavoritosTable, FavoritoRow>,
          ),
          FavoritoRow,
          PrefetchHooks Function()
        > {
  $$FavoritosTableTableManager(_$AppDatabase db, $FavoritosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoritosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoritosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoritosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> listaId = const Value.absent(),
                Value<String> tipo = const Value.absent(),
                Value<String> extId = const Value.absent(),
                Value<int> adicionadoEm = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FavoritosCompanion(
                listaId: listaId,
                tipo: tipo,
                extId: extId,
                adicionadoEm: adicionadoEm,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String listaId,
                required String tipo,
                required String extId,
                required int adicionadoEm,
                Value<int> rowid = const Value.absent(),
              }) => FavoritosCompanion.insert(
                listaId: listaId,
                tipo: tipo,
                extId: extId,
                adicionadoEm: adicionadoEm,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FavoritosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FavoritosTable,
      FavoritoRow,
      $$FavoritosTableFilterComposer,
      $$FavoritosTableOrderingComposer,
      $$FavoritosTableAnnotationComposer,
      $$FavoritosTableCreateCompanionBuilder,
      $$FavoritosTableUpdateCompanionBuilder,
      (
        FavoritoRow,
        BaseReferences<_$AppDatabase, $FavoritosTable, FavoritoRow>,
      ),
      FavoritoRow,
      PrefetchHooks Function()
    >;
typedef $$CanaisRecentesTableCreateCompanionBuilder =
    CanaisRecentesCompanion Function({
      required String listaId,
      required String extId,
      required int assistidoEm,
      Value<int> rowid,
    });
typedef $$CanaisRecentesTableUpdateCompanionBuilder =
    CanaisRecentesCompanion Function({
      Value<String> listaId,
      Value<String> extId,
      Value<int> assistidoEm,
      Value<int> rowid,
    });

class $$CanaisRecentesTableFilterComposer
    extends Composer<_$AppDatabase, $CanaisRecentesTable> {
  $$CanaisRecentesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get assistidoEm => $composableBuilder(
    column: $table.assistidoEm,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CanaisRecentesTableOrderingComposer
    extends Composer<_$AppDatabase, $CanaisRecentesTable> {
  $$CanaisRecentesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get assistidoEm => $composableBuilder(
    column: $table.assistidoEm,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CanaisRecentesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CanaisRecentesTable> {
  $$CanaisRecentesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get extId =>
      $composableBuilder(column: $table.extId, builder: (column) => column);

  GeneratedColumn<int> get assistidoEm => $composableBuilder(
    column: $table.assistidoEm,
    builder: (column) => column,
  );
}

class $$CanaisRecentesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CanaisRecentesTable,
          RecenteRow,
          $$CanaisRecentesTableFilterComposer,
          $$CanaisRecentesTableOrderingComposer,
          $$CanaisRecentesTableAnnotationComposer,
          $$CanaisRecentesTableCreateCompanionBuilder,
          $$CanaisRecentesTableUpdateCompanionBuilder,
          (
            RecenteRow,
            BaseReferences<_$AppDatabase, $CanaisRecentesTable, RecenteRow>,
          ),
          RecenteRow,
          PrefetchHooks Function()
        > {
  $$CanaisRecentesTableTableManager(
    _$AppDatabase db,
    $CanaisRecentesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CanaisRecentesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CanaisRecentesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CanaisRecentesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> listaId = const Value.absent(),
                Value<String> extId = const Value.absent(),
                Value<int> assistidoEm = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CanaisRecentesCompanion(
                listaId: listaId,
                extId: extId,
                assistidoEm: assistidoEm,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String listaId,
                required String extId,
                required int assistidoEm,
                Value<int> rowid = const Value.absent(),
              }) => CanaisRecentesCompanion.insert(
                listaId: listaId,
                extId: extId,
                assistidoEm: assistidoEm,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CanaisRecentesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CanaisRecentesTable,
      RecenteRow,
      $$CanaisRecentesTableFilterComposer,
      $$CanaisRecentesTableOrderingComposer,
      $$CanaisRecentesTableAnnotationComposer,
      $$CanaisRecentesTableCreateCompanionBuilder,
      $$CanaisRecentesTableUpdateCompanionBuilder,
      (
        RecenteRow,
        BaseReferences<_$AppDatabase, $CanaisRecentesTable, RecenteRow>,
      ),
      RecenteRow,
      PrefetchHooks Function()
    >;
typedef $$SyncInfoTableCreateCompanionBuilder =
    SyncInfoCompanion Function({
      required String listaId,
      Value<int?> ultimaAtualizacao,
      Value<int?> ultimoEpg,
      Value<int> totalCanais,
      Value<int> totalFilmes,
      Value<int> totalSeries,
      Value<int> ignoradas,
      Value<String?> epgUrl,
      Value<int> rowid,
    });
typedef $$SyncInfoTableUpdateCompanionBuilder =
    SyncInfoCompanion Function({
      Value<String> listaId,
      Value<int?> ultimaAtualizacao,
      Value<int?> ultimoEpg,
      Value<int> totalCanais,
      Value<int> totalFilmes,
      Value<int> totalSeries,
      Value<int> ignoradas,
      Value<String?> epgUrl,
      Value<int> rowid,
    });

class $$SyncInfoTableFilterComposer
    extends Composer<_$AppDatabase, $SyncInfoTable> {
  $$SyncInfoTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ultimaAtualizacao => $composableBuilder(
    column: $table.ultimaAtualizacao,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ultimoEpg => $composableBuilder(
    column: $table.ultimoEpg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalCanais => $composableBuilder(
    column: $table.totalCanais,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalFilmes => $composableBuilder(
    column: $table.totalFilmes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalSeries => $composableBuilder(
    column: $table.totalSeries,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ignoradas => $composableBuilder(
    column: $table.ignoradas,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get epgUrl => $composableBuilder(
    column: $table.epgUrl,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncInfoTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncInfoTable> {
  $$SyncInfoTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ultimaAtualizacao => $composableBuilder(
    column: $table.ultimaAtualizacao,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ultimoEpg => $composableBuilder(
    column: $table.ultimoEpg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalCanais => $composableBuilder(
    column: $table.totalCanais,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalFilmes => $composableBuilder(
    column: $table.totalFilmes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalSeries => $composableBuilder(
    column: $table.totalSeries,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ignoradas => $composableBuilder(
    column: $table.ignoradas,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get epgUrl => $composableBuilder(
    column: $table.epgUrl,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncInfoTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncInfoTable> {
  $$SyncInfoTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<int> get ultimaAtualizacao => $composableBuilder(
    column: $table.ultimaAtualizacao,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ultimoEpg =>
      $composableBuilder(column: $table.ultimoEpg, builder: (column) => column);

  GeneratedColumn<int> get totalCanais => $composableBuilder(
    column: $table.totalCanais,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalFilmes => $composableBuilder(
    column: $table.totalFilmes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalSeries => $composableBuilder(
    column: $table.totalSeries,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ignoradas =>
      $composableBuilder(column: $table.ignoradas, builder: (column) => column);

  GeneratedColumn<String> get epgUrl =>
      $composableBuilder(column: $table.epgUrl, builder: (column) => column);
}

class $$SyncInfoTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncInfoTable,
          SyncRow,
          $$SyncInfoTableFilterComposer,
          $$SyncInfoTableOrderingComposer,
          $$SyncInfoTableAnnotationComposer,
          $$SyncInfoTableCreateCompanionBuilder,
          $$SyncInfoTableUpdateCompanionBuilder,
          (SyncRow, BaseReferences<_$AppDatabase, $SyncInfoTable, SyncRow>),
          SyncRow,
          PrefetchHooks Function()
        > {
  $$SyncInfoTableTableManager(_$AppDatabase db, $SyncInfoTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncInfoTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncInfoTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncInfoTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> listaId = const Value.absent(),
                Value<int?> ultimaAtualizacao = const Value.absent(),
                Value<int?> ultimoEpg = const Value.absent(),
                Value<int> totalCanais = const Value.absent(),
                Value<int> totalFilmes = const Value.absent(),
                Value<int> totalSeries = const Value.absent(),
                Value<int> ignoradas = const Value.absent(),
                Value<String?> epgUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncInfoCompanion(
                listaId: listaId,
                ultimaAtualizacao: ultimaAtualizacao,
                ultimoEpg: ultimoEpg,
                totalCanais: totalCanais,
                totalFilmes: totalFilmes,
                totalSeries: totalSeries,
                ignoradas: ignoradas,
                epgUrl: epgUrl,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String listaId,
                Value<int?> ultimaAtualizacao = const Value.absent(),
                Value<int?> ultimoEpg = const Value.absent(),
                Value<int> totalCanais = const Value.absent(),
                Value<int> totalFilmes = const Value.absent(),
                Value<int> totalSeries = const Value.absent(),
                Value<int> ignoradas = const Value.absent(),
                Value<String?> epgUrl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncInfoCompanion.insert(
                listaId: listaId,
                ultimaAtualizacao: ultimaAtualizacao,
                ultimoEpg: ultimoEpg,
                totalCanais: totalCanais,
                totalFilmes: totalFilmes,
                totalSeries: totalSeries,
                ignoradas: ignoradas,
                epgUrl: epgUrl,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncInfoTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncInfoTable,
      SyncRow,
      $$SyncInfoTableFilterComposer,
      $$SyncInfoTableOrderingComposer,
      $$SyncInfoTableAnnotationComposer,
      $$SyncInfoTableCreateCompanionBuilder,
      $$SyncInfoTableUpdateCompanionBuilder,
      (SyncRow, BaseReferences<_$AppDatabase, $SyncInfoTable, SyncRow>),
      SyncRow,
      PrefetchHooks Function()
    >;
typedef $$MarcacoesTableCreateCompanionBuilder =
    MarcacoesCompanion Function({
      required String listaId,
      required String chave,
      required String tipo,
      required String amostras,
      required int atualizadoEm,
      Value<int> rowid,
    });
typedef $$MarcacoesTableUpdateCompanionBuilder =
    MarcacoesCompanion Function({
      Value<String> listaId,
      Value<String> chave,
      Value<String> tipo,
      Value<String> amostras,
      Value<int> atualizadoEm,
      Value<int> rowid,
    });

class $$MarcacoesTableFilterComposer
    extends Composer<_$AppDatabase, $MarcacoesTable> {
  $$MarcacoesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chave => $composableBuilder(
    column: $table.chave,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get amostras => $composableBuilder(
    column: $table.amostras,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get atualizadoEm => $composableBuilder(
    column: $table.atualizadoEm,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MarcacoesTableOrderingComposer
    extends Composer<_$AppDatabase, $MarcacoesTable> {
  $$MarcacoesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chave => $composableBuilder(
    column: $table.chave,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get amostras => $composableBuilder(
    column: $table.amostras,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get atualizadoEm => $composableBuilder(
    column: $table.atualizadoEm,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MarcacoesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MarcacoesTable> {
  $$MarcacoesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get chave =>
      $composableBuilder(column: $table.chave, builder: (column) => column);

  GeneratedColumn<String> get tipo =>
      $composableBuilder(column: $table.tipo, builder: (column) => column);

  GeneratedColumn<String> get amostras =>
      $composableBuilder(column: $table.amostras, builder: (column) => column);

  GeneratedColumn<int> get atualizadoEm => $composableBuilder(
    column: $table.atualizadoEm,
    builder: (column) => column,
  );
}

class $$MarcacoesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MarcacoesTable,
          MarcacaoRow,
          $$MarcacoesTableFilterComposer,
          $$MarcacoesTableOrderingComposer,
          $$MarcacoesTableAnnotationComposer,
          $$MarcacoesTableCreateCompanionBuilder,
          $$MarcacoesTableUpdateCompanionBuilder,
          (
            MarcacaoRow,
            BaseReferences<_$AppDatabase, $MarcacoesTable, MarcacaoRow>,
          ),
          MarcacaoRow,
          PrefetchHooks Function()
        > {
  $$MarcacoesTableTableManager(_$AppDatabase db, $MarcacoesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MarcacoesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MarcacoesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MarcacoesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> listaId = const Value.absent(),
                Value<String> chave = const Value.absent(),
                Value<String> tipo = const Value.absent(),
                Value<String> amostras = const Value.absent(),
                Value<int> atualizadoEm = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MarcacoesCompanion(
                listaId: listaId,
                chave: chave,
                tipo: tipo,
                amostras: amostras,
                atualizadoEm: atualizadoEm,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String listaId,
                required String chave,
                required String tipo,
                required String amostras,
                required int atualizadoEm,
                Value<int> rowid = const Value.absent(),
              }) => MarcacoesCompanion.insert(
                listaId: listaId,
                chave: chave,
                tipo: tipo,
                amostras: amostras,
                atualizadoEm: atualizadoEm,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MarcacoesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MarcacoesTable,
      MarcacaoRow,
      $$MarcacoesTableFilterComposer,
      $$MarcacoesTableOrderingComposer,
      $$MarcacoesTableAnnotationComposer,
      $$MarcacoesTableCreateCompanionBuilder,
      $$MarcacoesTableUpdateCompanionBuilder,
      (
        MarcacaoRow,
        BaseReferences<_$AppDatabase, $MarcacoesTable, MarcacaoRow>,
      ),
      MarcacaoRow,
      PrefetchHooks Function()
    >;
typedef $$ReferenciasItensTableCreateCompanionBuilder =
    ReferenciasItensCompanion Function({
      required String listaId,
      required String tipo,
      required String extId,
      required String nome,
      Value<int?> ano,
      Value<int> rowid,
    });
typedef $$ReferenciasItensTableUpdateCompanionBuilder =
    ReferenciasItensCompanion Function({
      Value<String> listaId,
      Value<String> tipo,
      Value<String> extId,
      Value<String> nome,
      Value<int?> ano,
      Value<int> rowid,
    });

class $$ReferenciasItensTableFilterComposer
    extends Composer<_$AppDatabase, $ReferenciasItensTable> {
  $$ReferenciasItensTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ano => $composableBuilder(
    column: $table.ano,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReferenciasItensTableOrderingComposer
    extends Composer<_$AppDatabase, $ReferenciasItensTable> {
  $$ReferenciasItensTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get listaId => $composableBuilder(
    column: $table.listaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extId => $composableBuilder(
    column: $table.extId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ano => $composableBuilder(
    column: $table.ano,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReferenciasItensTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReferenciasItensTable> {
  $$ReferenciasItensTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get listaId =>
      $composableBuilder(column: $table.listaId, builder: (column) => column);

  GeneratedColumn<String> get tipo =>
      $composableBuilder(column: $table.tipo, builder: (column) => column);

  GeneratedColumn<String> get extId =>
      $composableBuilder(column: $table.extId, builder: (column) => column);

  GeneratedColumn<String> get nome =>
      $composableBuilder(column: $table.nome, builder: (column) => column);

  GeneratedColumn<int> get ano =>
      $composableBuilder(column: $table.ano, builder: (column) => column);
}

class $$ReferenciasItensTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReferenciasItensTable,
          ReferenciaRow,
          $$ReferenciasItensTableFilterComposer,
          $$ReferenciasItensTableOrderingComposer,
          $$ReferenciasItensTableAnnotationComposer,
          $$ReferenciasItensTableCreateCompanionBuilder,
          $$ReferenciasItensTableUpdateCompanionBuilder,
          (
            ReferenciaRow,
            BaseReferences<
              _$AppDatabase,
              $ReferenciasItensTable,
              ReferenciaRow
            >,
          ),
          ReferenciaRow,
          PrefetchHooks Function()
        > {
  $$ReferenciasItensTableTableManager(
    _$AppDatabase db,
    $ReferenciasItensTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReferenciasItensTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReferenciasItensTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReferenciasItensTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> listaId = const Value.absent(),
                Value<String> tipo = const Value.absent(),
                Value<String> extId = const Value.absent(),
                Value<String> nome = const Value.absent(),
                Value<int?> ano = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReferenciasItensCompanion(
                listaId: listaId,
                tipo: tipo,
                extId: extId,
                nome: nome,
                ano: ano,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String listaId,
                required String tipo,
                required String extId,
                required String nome,
                Value<int?> ano = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReferenciasItensCompanion.insert(
                listaId: listaId,
                tipo: tipo,
                extId: extId,
                nome: nome,
                ano: ano,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReferenciasItensTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReferenciasItensTable,
      ReferenciaRow,
      $$ReferenciasItensTableFilterComposer,
      $$ReferenciasItensTableOrderingComposer,
      $$ReferenciasItensTableAnnotationComposer,
      $$ReferenciasItensTableCreateCompanionBuilder,
      $$ReferenciasItensTableUpdateCompanionBuilder,
      (
        ReferenciaRow,
        BaseReferences<_$AppDatabase, $ReferenciasItensTable, ReferenciaRow>,
      ),
      ReferenciaRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CategoriasTableTableManager get categorias =>
      $$CategoriasTableTableManager(_db, _db.categorias);
  $$CanaisTableTableManager get canais =>
      $$CanaisTableTableManager(_db, _db.canais);
  $$FilmesTableTableManager get filmes =>
      $$FilmesTableTableManager(_db, _db.filmes);
  $$SeriesTableTableManager get series =>
      $$SeriesTableTableManager(_db, _db.series);
  $$EpisodiosTableTableManager get episodios =>
      $$EpisodiosTableTableManager(_db, _db.episodios);
  $$ProgramasEpgTableTableManager get programasEpg =>
      $$ProgramasEpgTableTableManager(_db, _db.programasEpg);
  $$ProgressosTableTableManager get progressos =>
      $$ProgressosTableTableManager(_db, _db.progressos);
  $$FavoritosTableTableManager get favoritos =>
      $$FavoritosTableTableManager(_db, _db.favoritos);
  $$CanaisRecentesTableTableManager get canaisRecentes =>
      $$CanaisRecentesTableTableManager(_db, _db.canaisRecentes);
  $$SyncInfoTableTableManager get syncInfo =>
      $$SyncInfoTableTableManager(_db, _db.syncInfo);
  $$MarcacoesTableTableManager get marcacoes =>
      $$MarcacoesTableTableManager(_db, _db.marcacoes);
  $$ReferenciasItensTableTableManager get referenciasItens =>
      $$ReferenciasItensTableTableManager(_db, _db.referenciasItens);
}
