import 'package:flutter/material.dart';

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
};

String activityLabel(String action) {
  final known = _labels[action];
  if (known != null) return known.$1;
  final words = action.replaceAll(RegExp(r'[_.]+'), ' ').trim();
  return words.isEmpty ? action : words[0].toUpperCase() + words.substring(1);
}

IconData activityIcon(String action) =>
    _labels[action]?.$2 ?? Icons.bolt_rounded;
