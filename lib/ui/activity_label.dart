import 'package:flutter/material.dart';

import '../data/models.dart';

/// Plain words and an icon for each kind of logged action; unknown ones read as words.
const _labels = {
  'grant_created': ('Permission granted', Icons.verified_user_outlined),
  'grant_revoked': ('Permission revoked', Icons.remove_moderator_outlined),
  'grant_updated': ('Permission updated', Icons.edit_outlined),
  'verify': ('Permission checked', Icons.fact_check_outlined),
  'profile_access': ('Details shared', Icons.badge_outlined),
  'credential_issued': ('Sign-in pass issued', Icons.key_outlined),
  'sign_in_approved': ('Sign-in approved', Icons.login_rounded),
  'sign_in_collected': ('Signed in to a site', Icons.how_to_reg_rounded),
  'sign_in_ended': ('Sign-in ended', Icons.power_settings_new_rounded),
  'site_allowed': ('Site allowed', Icons.public_rounded),
  'site_declined': ('Site declined', Icons.public_off_rounded),
  'permission_request_declined': (
    'Permission request declined',
    Icons.do_not_disturb_on_outlined,
  ),
  'permission_requested': ('Permission requested', Icons.shield_outlined),
  'site_removed': ('Site removed', Icons.public_off_rounded),
  'detail_suggested': ('Detail suggested', Icons.smart_toy_outlined),
  'file_download': ('File downloaded', Icons.download_rounded),
  'email_verified': ('Email verified', Icons.mark_email_read_outlined),
  'email_verification_sent': (
    'Verification code sent',
    Icons.mail_outline_rounded,
  ),
  'reached_you': ('Reached you', Icons.notifications_active_outlined),
  'logged_out_everywhere': ('Signed out everywhere', Icons.logout_rounded),
  'app_session_ended': ('Signed out of the app', Icons.logout_rounded),
  'agent_replaced': ('Agent reconnected', Icons.sync_rounded),
  'agent_revoked': ('Agent revoked', Icons.block_rounded),
  'agent_reactivated': ('Agent reactivated', Icons.restart_alt_rounded),
  'agent_attempt': ('Attempt refused', Icons.gpp_bad_outlined),
};

String activityLabel(String action) {
  final known = _labels[action];
  if (known != null) return known.$1;
  final words = action.replaceAll(RegExp(r'[_.]+'), ' ').trim();
  return words.isEmpty ? action : words[0].toUpperCase() + words.substring(1);
}

IconData activityIcon(String action) =>
    _labels[action]?.$2 ?? Icons.bolt_rounded;

/// An agent's attempt that is waiting on the person (their permission, or a site
/// to allow): shown in amber, neither allowed nor refused yet.
bool isWaiting(AuditLog l) =>
    (l.action == 'agent_attempt' || l.action == 'sign_in_approved') &&
    (l.reason ?? '').startsWith('awaiting_');

/// What an entry says, in plain words. An agent's attempts say what it tried and
/// why it was refused or what it's waiting for.
String logTitle(AuditLog l) {
  final reason = l.reason ?? '';
  if (l.action == 'sign_in_approved') {
    return switch (reason) {
      'awaiting_permission' => 'Tried to sign in, needs your permission',
      'awaiting_person' => 'Tried to sign in, needs you to allow the site',
      _ => activityLabel(l.action),
    };
  }
  if (l.action != 'agent_attempt') return activityLabel(l.action);
  final pass = l.metadata['via'] == 'pass';
  return switch (reason) {
    'awaiting_permission' =>
      pass
          ? 'Asked for a sign-in pass, needs your permission'
          : 'Tried to sign in, needs your permission',
    'awaiting_site' || 'awaiting_person' =>
      pass
          ? 'Asked for a sign-in pass, needs you to allow the site'
          : 'Tried to sign in, needs you to allow the site',
    'code_not_found' => 'Sign-in refused: unknown code',
    'code_expired' => 'Sign-in refused: code expired',
    'code_already_used' => 'Sign-in refused: code already used',
    'domain_mismatch' => 'Sign-in refused: code from another site',
    'choose_grant' => "Sign-in refused: didn't say which permission",
    'unknown_site' => 'Sign-in pass refused: site not on Assentry',
    'grant_not_found' || 'grant_revoked' || 'grant_expired' =>
      pass
          ? 'Sign-in pass refused: no such permission'
          : 'Sign-in refused: no such permission',
    _ => pass ? 'Sign-in pass refused' : 'Sign-in refused',
  };
}

/// The icon for an entry: an hourglass while an attempt waits on the person.
IconData logIcon(AuditLog l) =>
    isWaiting(l) ? Icons.hourglass_top_rounded : activityIcon(l.action);

/// What a waiting attempt is asking for, as a key: two rows that would read the
/// same, for the same agent and site, are one ask. Null for anything that isn't waiting.
String? askKey(AuditLog l) => isWaiting(l)
    ? [logTitle(l), l.agentId, l.partnerDomain].join('|')
    : null;

/// The entries to show, newest first. An agent that keeps trying while it waits on
/// you is one ask, so its repeats fold into the newest entry: one notification, one
/// entry. Everything else is listed as it happened.
List<AuditLog> foldRepeats(Iterable<AuditLog> logs) {
  final seen = <String>{};
  final out = <AuditLog>[];
  for (final l in logs) {
    final key = askKey(l);
    if (key != null && !seen.add(key)) continue;
    out.add(l);
  }
  return out;
}
