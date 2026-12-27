// What the Assentry API returns, as the website reads it (frontend/src/lib/types.ts
// and the panels in the assentry repo). Field names match the API exactly.

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();
DateTime _dateOr(Object? v) =>
    _date(v) ?? DateTime.fromMillisecondsSinceEpoch(0);
List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) =>
    ((v as List?) ?? const [])
        .map((e) => f(Map<String, dynamic>.from(e as Map)))
        .toList();

class Person {
  const Person({required this.id, required this.email, this.name, this.avatar});
  final String id;
  final String email;
  final String? name;

  /// Changes whenever the photo does; null when there is none.
  final String? avatar;

  factory Person.fromJson(Map<String, dynamic> j) => Person(
    id: '${j['id']}',
    email: '${j['email']}',
    name: j['name'] as String?,
    avatar: j['avatar'] as String?,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'name': name,
    'avatar': avatar,
  };

  Person withAvatar(String? a) =>
      Person(id: id, email: email, name: name, avatar: a);

  /// Up to two letters for the initials circle.
  String get initials {
    final source = (name?.trim().isNotEmpty ?? false) ? name!.trim() : email;
    final parts = source
        .split(RegExp(r'[\s@._-]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if ((name?.trim().isNotEmpty ?? false) && parts.length > 1) {
      return (parts.first[0] + parts.last[0]).toUpperCase();
    }
    return parts.first
        .substring(0, parts.first.length >= 2 ? 2 : 1)
        .toUpperCase();
  }
}

const platformLabels = {
  'claude': 'Claude',
  'chatgpt': 'ChatGPT',
  'grok': 'Grok',
  'other': 'Other',
};

class Agent {
  const Agent({
    required this.id,
    required this.platform,
    this.label,
    required this.createdAt,
    this.revokedAt,
  });
  final String id;
  final String platform;
  final String? label;
  final DateTime createdAt;
  final DateTime? revokedAt;
  bool get active => revokedAt == null;
  String get platformLabel => platformLabels[platform] ?? 'Other';
  String get name => (label?.isNotEmpty ?? false) ? label! : platformLabel;

  factory Agent.fromJson(Map<String, dynamic> j) => Agent(
    id: '${j['id']}',
    platform: '${j['platform']}',
    label: j['label'] as String?,
    createdAt: _dateOr(j['createdAt']),
    revokedAt: _date(j['revokedAt']),
  );
}

class Grant {
  const Grant({
    required this.id,
    required this.agentId,
    required this.consentedFields,
    required this.expiresAt,
    this.revokedAt,
    required this.createdAt,
  });
  final String id;
  final String agentId;
  final List<String> consentedFields;
  final DateTime expiresAt;
  final DateTime? revokedAt;
  final DateTime createdAt;

  bool get active => revokedAt == null && expiresAt.isAfter(DateTime.now());

  /// Same words as the website: Active, Expired or Revoked.
  String get status => revokedAt != null
      ? 'Revoked'
      : (expiresAt.isBefore(DateTime.now()) ? 'Expired' : 'Active');

  factory Grant.fromJson(Map<String, dynamic> j) => Grant(
    id: '${j['id']}',
    agentId: '${j['agentId']}',
    consentedFields: ((j['consentedFields'] as List?) ?? const [])
        .map((e) => '$e')
        .toList(),
    expiresAt: _dateOr(j['expiresAt']),
    revokedAt: _date(j['revokedAt']),
    createdAt: _dateOr(j['createdAt']),
  );
}

class AuditLog {
  const AuditLog({
    required this.id,
    required this.action,
    required this.result,
    this.reason,
    required this.createdAt,
    this.partnerName,
    this.agentName,
    this.agentId,
    this.partnerDomain,
    this.grantExpiresAt,
    this.metadata = const {},
  });
  final String id;
  final String action;
  final String result;
  final String? reason;
  final DateTime createdAt;
  final String? partnerName;
  final String? agentName;

  /// The agent's id, when an agent was involved.
  final String? agentId;

  /// The site's web address, when a site was involved.
  final String? partnerDomain;

  /// When the permission this entry is about runs out, if it does.
  final DateTime? grantExpiresAt;

  /// What else was recorded: details asked for and shared, the file, the device, and so on.
  final Map<String, dynamic> metadata;

  factory AuditLog.fromJson(Map<String, dynamic> j) {
    final agent = j['agent'] == null
        ? null
        : Agent.fromJson(Map<String, dynamic>.from(j['agent'] as Map));
    return AuditLog(
      id: '${j['id']}',
      action: '${j['action']}',
      result: '${j['result']}',
      reason: j['reason'] as String?,
      createdAt: _dateOr(j['createdAt']),
      partnerName: (j['partner'] as Map?)?['name'] as String?,
      agentName: agent?.name,
      agentId: agent?.id,
      partnerDomain: (j['partner'] as Map?)?['domain'] as String?,
      grantExpiresAt: _date((j['grant'] as Map?)?['expiresAt']),
      metadata: j['metadata'] is Map
          ? Map<String, dynamic>.from(j['metadata'] as Map)
          : const {},
    );
  }
}

class SiteRef {
  const SiteRef({required this.name, this.domain, this.id});
  final String? id;
  final String name;
  final String? domain;
  factory SiteRef.fromJson(Map<String, dynamic> j) => SiteRef(
    id: j['id'] as String?,
    name: '${j['name']}',
    domain: j['domain'] as String?,
  );
  String get key => domain ?? name;
}

class AgentRef {
  const AgentRef({required this.id, this.label, required this.platform});
  final String id;
  final String? label;
  final String platform;
  factory AgentRef.fromJson(Map<String, dynamic> j) => AgentRef(
    id: '${j['id']}',
    label: j['label'] as String?,
    platform: '${j['platform']}',
  );

  /// The website shows the label, or else the platform as stored.
  String get name => (label?.isNotEmpty ?? false) ? label! : platform;

  /// How an agent is named in a sentence to the person: "Your Claude agent".
  /// The platform, not the label. A label is free text, and a sentence that
  /// opens with one ("Personal Auth assistance wants to sign in") reads like a
  /// company rather than something acting on your behalf. The label still
  /// names the agent on the agents screen, which is where it belongs. The
  /// service words its notifications the same way.
  String get phrase {
    final p = platformLabels[platform];
    return p == null || platform == 'other' ? 'Your agent' : 'Your $p agent';
  }
}

class SignIn {
  const SignIn({
    required this.id,
    required this.site,
    required this.agent,
    required this.signedInAt,
    this.endedAt,
    required this.active,
  });
  final String id;
  final SiteRef site;
  final AgentRef agent;
  final DateTime signedInAt;
  final DateTime? endedAt;
  final bool active;
  factory SignIn.fromJson(Map<String, dynamic> j) => SignIn(
    id: '${j['id']}',
    site: SiteRef.fromJson(Map<String, dynamic>.from(j['site'] as Map)),
    agent: AgentRef.fromJson(Map<String, dynamic>.from(j['agent'] as Map)),
    signedInAt: _dateOr(j['signedInAt']),
    endedAt: _date(j['endedAt']),
    active: j['active'] == true,
  );
}

class AsksFor {
  const AsksFor(this.label, this.required);
  final String label;
  final bool required;
}

class SiteRow {
  const SiteRow({
    required this.id,
    required this.site,
    this.agent,
    required this.asksFor,
    required this.requestedAt,
    this.allowedAt,
  });
  final String id;
  final SiteRef site;
  final AgentRef? agent;
  final List<AsksFor> asksFor;
  final DateTime requestedAt;
  final DateTime? allowedAt;
  factory SiteRow.fromJson(Map<String, dynamic> j) => SiteRow(
    id: '${j['id']}',
    site: SiteRef.fromJson(Map<String, dynamic>.from(j['site'] as Map)),
    agent: j['agent'] == null
        ? null
        : AgentRef.fromJson(Map<String, dynamic>.from(j['agent'] as Map)),
    asksFor: _list(
      j['asksFor'],
      (m) => AsksFor('${m['label']}', m['required'] == true),
    ),
    requestedAt: _dateOr(j['requestedAt']),
    allowedAt: _date(j['allowedAt']),
  );
}

class Sites {
  const Sites({this.pending = const [], this.allowed = const []});
  final List<SiteRow> pending;
  final List<SiteRow> allowed;
  factory Sites.fromJson(Map<String, dynamic> j) => Sites(
    pending: _list(j['pending'], SiteRow.fromJson),
    allowed: _list(j['allowed'], SiteRow.fromJson),
  );
}

/// The badges: details needing attention (Profile) and sites waiting (Activity).
class Notices {
  const Notices({this.count = 0, this.sites = 0, this.permissions = const []});
  final int count;
  final int sites;

  /// Agents waiting for the person to renew (or set up) their permission.
  final List<PermissionAsk> permissions;
  factory Notices.fromJson(Map<String, dynamic> j) => Notices(
    count: (j['count'] as num?)?.toInt() ?? 0,
    sites: (j['sites'] as num?)?.toInt() ?? 0,
    permissions: ((j['permissions'] as List?) ?? const [])
        .map((e) => PermissionAsk.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

/// An agent tried to act without an active permission, so the person is asked to
/// renew it (or set one up, if it never had one) instead of the agent just failing.
class PermissionAsk {
  const PermissionAsk({
    required this.id,
    required this.agent,
    this.siteName,
    this.siteDomain,
    this.grant,
    this.requestedAt,
  });
  final String id;
  final Agent agent;

  /// When this ask started (the agent's latest attempt).
  final DateTime? requestedAt;
  final String? siteName;
  final String? siteDomain;

  /// The permission to renew: the one that ended last. Null if it never had one.
  final Grant? grant;

  factory PermissionAsk.fromJson(Map<String, dynamic> j) {
    final site = j['site'] is Map
        ? Map<String, dynamic>.from(j['site'] as Map)
        : null;
    return PermissionAsk(
      id: '${j['id']}',
      agent: Agent.fromJson(Map<String, dynamic>.from(j['agent'] as Map)),
      siteName: site?['name'] as String?,
      siteDomain: site?['domain'] as String?,
      grant: j['grant'] is Map
          ? Grant.fromJson(Map<String, dynamic>.from(j['grant'] as Map))
          : null,
      requestedAt: _date(j['requestedAt']),
    );
  }
}

// ---- Profile ----

const fieldTypes = [
  'text',
  'long_text',
  'email',
  'phone',
  'date',
  'url',
  'integer',
  'decimal',
  'boolean',
  'choice',
  'country',
  'address',
  'file',
];

const typeLabels = {
  'text': 'Text',
  'long_text': 'Long text',
  'email': 'Email',
  'phone': 'Phone number',
  'date': 'Date',
  'url': 'Web address',
  'integer': 'Whole number',
  'decimal': 'Number',
  'boolean': 'Yes / no',
  'choice': 'Choice from a list',
  'country': 'Country',
  'address': 'Address',
  'file': 'File',
};

class FileRules {
  const FileRules(this.contentTypes, this.maxBytes);
  final List<String> contentTypes;
  final int maxBytes;
}

class FieldDescription {
  const FieldDescription({
    required this.key,
    required this.label,
    required this.type,
    this.options = const [],
    this.file,
    this.site,
    this.required = false,
  });
  final String key;
  final String label;
  final String type;
  final List<String> options;
  final FileRules? file;

  /// For a site's own detail: the site that asked, and whether it's required.
  final SiteRef? site;
  final bool required;

  factory FieldDescription.fromJson(Map<String, dynamic> j) {
    final f = j['file'] as Map?;
    return FieldDescription(
      key: '${j['key']}',
      label: '${j['label']}',
      type: '${j['type']}',
      options: ((j['options'] as List?) ?? const []).map((e) => '$e').toList(),
      file: f == null
          ? null
          : FileRules(
              ((f['contentTypes'] as List?) ?? const [])
                  .map((e) => '$e')
                  .toList(),
              (f['maxBytes'] as num?)?.toInt() ?? 10 * 1024 * 1024,
            ),
      site: j['site'] == null
          ? null
          : SiteRef.fromJson(Map<String, dynamic>.from(j['site'] as Map)),
      required: j['required'] == true,
    );
  }
}

class Entry {
  const Entry({
    required this.value,
    required this.source,
    required this.status,
  });
  final Object? value;

  /// "person" or "agent".
  final String source;

  /// "confirmed" (Approved), "held" (Not approved) or "suggested" (from an agent, waiting).
  final String status;
  bool get approved => status == 'confirmed';
  bool get suggested => status == 'suggested';

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
    value: j['value'],
    source: '${j['source']}',
    status: '${j['status']}',
  );
}

class RequestNotice {
  const RequestNotice({
    required this.id,
    required this.key,
    required this.label,
    required this.type,
    required this.required,
    required this.site,
    required this.action,
  });
  final String id;
  final String key;
  final String label;
  final String type;
  final bool required;
  final SiteRef site;

  /// "fill", "share" or "approve".
  final String action;
  factory RequestNotice.fromJson(Map<String, dynamic> j) => RequestNotice(
    id: '${j['id']}',
    key: '${j['key']}',
    label: '${j['label']}',
    type: '${j['type']}',
    required: j['required'] == true,
    site: SiteRef.fromJson(Map<String, dynamic>.from(j['site'] as Map)),
    action: '${j['action']}',
  );
}

class EmailVerification {
  const EmailVerification(this.email, this.verified);
  final String email;
  final bool verified;
}

class ProfileData {
  const ProfileData({
    required this.standard,
    required this.custom,
    required this.siteDetails,
    required this.requests,
    required this.values,
    required this.agentAutoFill,
    this.emailVerification,
  });
  final List<FieldDescription> standard;
  final List<FieldDescription> custom;
  final List<FieldDescription> siteDetails;
  final List<RequestNotice> requests;
  final Map<String, Entry> values;
  final bool agentAutoFill;
  final EmailVerification? emailVerification;

  factory ProfileData.fromJson(Map<String, dynamic> j) {
    final ev = j['emailVerification'] as Map?;
    return ProfileData(
      standard: _list(j['standard'], FieldDescription.fromJson),
      custom: _list(j['custom'], FieldDescription.fromJson),
      siteDetails: _list(j['siteDetails'], FieldDescription.fromJson),
      requests: _list(j['requests'], RequestNotice.fromJson),
      values: {
        for (final e in ((j['values'] as Map?) ?? const {}).entries)
          '${e.key}': Entry.fromJson(Map<String, dynamic>.from(e.value as Map)),
      },
      agentAutoFill: (j['settings'] as Map?)?['agentAutoFill'] == true,
      emailVerification: ev == null
          ? null
          : EmailVerification('${ev['email']}', ev['verified'] == true),
    );
  }

  List<FieldDescription> get allFields => [
    ...standard,
    ...custom,
    ...siteDetails,
  ];
  String labelFor(String key) =>
      allFields.where((f) => f.key == key).firstOrNull?.label ?? key;
  List<MapEntry<String, Entry>> get suggestions =>
      values.entries.where((e) => e.value.suggested).toList();
}

// ---- Reaching you ----

class Ring {
  const Ring({
    required this.id,
    required this.kind,
    required this.itemId,
    required this.title,
    required this.body,
    this.agentName,
  });
  final String id;

  /// "site", "request" or "suggestion".
  final String kind;
  final String itemId;
  final String title;
  final String body;
  final String? agentName;

  factory Ring.fromJson(Map<String, dynamic> j) => Ring(
    id: '${j['id']}',
    kind: '${j['kind']}',
    itemId: '${j['itemId']}',
    title: '${j['title']}',
    body: '${j['body']}',
    agentName: j['agentName'] as String?,
  );
}

class ReachAgent {
  const ReachAgent({
    required this.id,
    this.label,
    required this.platform,
    required this.mayRing,
    required this.muted,
  });
  final String id;
  final String? label;
  final String platform;
  final bool mayRing;
  final bool muted;
  String get name => (label?.isNotEmpty ?? false)
      ? label!
      : (platformLabels[platform] ?? 'Other');
  factory ReachAgent.fromJson(Map<String, dynamic> j) => ReachAgent(
    id: '${j['id']}',
    label: j['label'] as String?,
    platform: '${j['platform']}',
    mayRing: j['mayRing'] != false,
    muted: j['muted'] == true,
  );
}

class ReachSettings {
  const ReachSettings({
    required this.notifyAfter,
    required this.urgentAfter,
    required this.ring,
    required this.ringEvery,
    this.ringTone = 'chime',
    required this.email,
    required this.emailAfter,
    this.quietStart,
    this.quietEnd,
    this.activity = 'important',
    required this.agents,
  });
  final int notifyAfter;
  final int urgentAfter;
  final bool ring;

  /// Rings a minute in, then every this many minutes until 10 minutes: 1, 2, 3 or 5.
  final int ringEvery;

  /// One of the app's tones (data/ring.dart).
  final String ringTone;
  final bool email;
  final int emailAfter;
  final String? quietStart;
  final String? quietEnd;

  /// Being told what agents did, as it happens, whether or not anything is
  /// waiting: 'off', 'important' or 'all'.
  final String activity;
  final List<ReachAgent> agents;

  factory ReachSettings.fromJson(Map<String, dynamic> j) => ReachSettings(
    notifyAfter: (j['notifyAfter'] as num?)?.toInt() ?? 1,
    urgentAfter: (j['urgentAfter'] as num?)?.toInt() ?? 10,
    ring: j['ring'] == true,
    ringEvery: (j['ringEvery'] as num?)?.toInt() ?? 3,
    ringTone: j['ringTone'] as String? ?? 'chime',
    email: j['email'] == true,
    emailAfter: (j['emailAfter'] as num?)?.toInt() ?? 60,
    quietStart: j['quietStart'] as String?,
    quietEnd: j['quietEnd'] as String?,
    activity: j['activity'] as String? ?? 'important',
    agents: _list(j['agents'], ReachAgent.fromJson),
  );
}
