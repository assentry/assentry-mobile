import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/nav.dart';
import '../../ui/scroll_to_top.dart';
import '../../ui/template/app_page.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import 'add_detail_screen.dart';
import 'detail_screen.dart';
import 'value_input.dart';

/// The website's profile: Needs your attention, Your data, Requested by sites, Your own data,
/// and the auto-fill setting. Each detail opens its own page to change it.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.profile;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        final data = Store.instance.profile;
        return AppPage(
          title: 'Your profile',
          subtitle: 'What your agents may share',
          controller: scroll,
          onRefresh: Store.instance.refreshProfile,
          slivers: data == null
              ? [
                  Box(
                    Store.instance.offline
                        ? Notice(
                            title: "Couldn't load your profile.",
                            body: 'Check your connection and try again.',
                            action: 'Try again',
                            onAction: Store.instance.refreshProfile,
                          )
                        : const Column(
                            children: [Skeleton(rows: 5), Skeleton(rows: 3)],
                          ),
                  ),
                ]
              : _sections(context, data),
        );
      },
    );
  }

  List<Widget> _sections(BuildContext context, ProfileData data) {
    final suggestions = data.suggestions;
    void open(
      FieldDescription f, {
      SiteRef? site,
      bool required = false,
      bool removable = false,
    }) => Nav.open(
      context,
      DetailScreen(
        fieldKey: f.key,
        site: site,
        required: required,
        removable: removable,
      ),
      id: 'detail:${f.key}',
    );

    return [
      if (data.requests.isNotEmpty || suggestions.isNotEmpty)
        Box(
          CardGroup(
            title: 'Needs your attention',
            intro: 'Sites your agent signed in to asked for these, and your agent may have suggested some answers.',
            border: GT.warn,
            children: [
              for (final s in suggestions)
                RowTile(
                  leading: Icon(Icons.smart_toy_outlined, color: GT.brand),
                  title:
                      'Your agent suggested a value for ${data.labelFor(s.key)}',
                  subtitle: 'Check it, set it to Approved and save.',
                  onTap: () {
                    final f = data.allFields
                        .where((x) => x.key == s.key)
                        .firstOrNull;
                    if (f != null) open(f);
                  },
                ),
              for (final r in data.requests) _RequestRow(request: r),
            ],
          ),
        ),
      Box(
        CardGroup(
          title: 'Your data',
          children: [
            for (final f in data.standard)
              _DetailRow(
                field: f,
                entry: data.values[f.key],
                email: f.key == 'email' ? data.emailVerification : null,
                onTap: () => open(f),
              ),
          ],
        ),
      ),
      if (data.siteDetails.isNotEmpty)
        Box(
          CardGroup(
            title: 'Requested by sites',
            intro: "Data a site asked for that isn't in the list above. Each is only ever shared with the site that asked.",
            children: [
              for (final f in data.siteDetails)
                _DetailRow(
                  field: f,
                  entry: data.values[f.key],
                  site:
                      '${f.site?.name ?? ''}${f.required ? ' · required' : ''}',
                  onTap: () => open(f, site: f.site, required: f.required),
                ),
            ],
          ),
        ),
      Box(
        CardGroup(
          title: 'Your own data',
          intro: "Anything else about you. These are for you; sites don't receive them.",
          children: [
            for (final f in data.custom)
              _DetailRow(
                field: f,
                entry: data.values[f.key],
                onTap: () => open(f, removable: true),
              ),
            RowTile(
              leading: Icon(Icons.add_circle_outline_rounded, color: GT.brand),
              title: 'Add a detail',
              titleColor: GT.brand,
              onTap: () => Nav.open(context, const AddDetailScreen()),
            ),
          ],
        ),
      ),
      Box(
        CardGroup(
          children: [
            SwitchRow(
              title: 'Let my agent fill in missing details without asking',
              subtitle: "When a site asks for something you haven't filled in, your agent can supply it if it knows. Off: its answers wait here for you to confirm.",
              value: data.agentAutoFill,
              onChanged: (v) async {
                try {
                  await Api.instance.put('/me/settings', {'agentAutoFill': v});
                  await Store.instance.refreshProfile();
                } on ApiError catch (e) {
                  Toast.show(e.message, error: true);
                }
              },
            ),
          ],
        ),
      ),
    ];
  }
}

/// One detail: its name, its value (or "Not set"), and whether it's approved for sharing.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.field,
    required this.entry,
    required this.onTap,
    this.site,
    this.email,
  });
  final FieldDescription field;
  final Entry? entry;
  final VoidCallback onTap;
  final String? site;
  final EmailVerification? email;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final declared =
        e != null && (field.type == 'file' || !isEmptyValue(e.value));
    final notes = [
      if (site != null && site!.isNotEmpty) site!,
      if (e?.suggested ?? false) 'Suggested by your agent',
      if (e != null && e.source == 'agent' && !e.suggested) 'from your agent',
    ];
    return RowTile(
      title: field.label,
      subtitle: declared ? describeValue(field, e.value) : 'Not set',
      detail: notes.isEmpty ? null : notes.join(' · '),
      onTap: onTap,
      trailing: !declared
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusChip(
                  e.approved ? 'Approved' : 'Not approved',
                  tone: e.approved ? Tone.success : Tone.neutral,
                ),
                if (email != null) ...[
                  const SizedBox(height: 4),
                  StatusChip(
                    email!.verified ? 'Verified' : 'Not verified',
                    tone: email!.verified ? Tone.success : Tone.warn,
                  ),
                ],
              ],
            ),
    );
  }
}

/// "{site} asks for your {detail}", with the website's actions.
class _RequestRow extends StatefulWidget {
  const _RequestRow({required this.request});
  final RequestNotice request;
  @override
  State<_RequestRow> createState() => _RequestRowState();
}

class _RequestRowState extends State<_RequestRow> {
  bool _busy = false;

  Future<void> _act(String path, [Object? body]) async {
    setState(() => _busy = true);
    try {
      await Api.instance.post(path, body);
      await Store.instance.refreshProfile();
    } on ApiError catch (e) {
      Toast.show(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final explain = switch (r.action) {
      'share' => "You've filled this in, but your permission doesn't include it. Share it with this site?",
      'approve' => "You've filled this in but marked it Not approved, so no site gets it. Approve it to share it with sites that ask?",
      _ => 'Fill it in and set it to Approved to share it with this site.',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${r.site.name} asks for your ${r.label}',
                  style: T.rowTitle(),
                ),
              ),
              if (r.required) ...[
                const SizedBox(width: 8),
                const StatusChip('required', tone: Tone.warn),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(explain, style: T.secondary()),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (r.action == 'approve')
                Button(
                  'Approve',
                  small: true,
                  busy: _busy,
                  onTap: () => _act(
                    '/me/profile/values/${Api.enc(r.key)}/approval',
                    {'approved': true},
                  ),
                ),
              if (r.action == 'share')
                Button(
                  'Share with ${r.site.name}',
                  small: true,
                  busy: _busy,
                  onTap: () => _act('/me/requests/${r.id}/share'),
                ),
              if (r.action == 'fill')
                Button(
                  'Fill it in',
                  small: true,
                  onTap: () => Nav.open(
                    context,
                    DetailScreen(fieldKey: r.key),
                    id: 'detail:${r.key}',
                  ),
                ),
              Button(
                'Dismiss',
                small: true,
                kind: ButtonKind.ghost,
                onTap: _busy
                    ? null
                    : () => _act('/me/requests/${r.id}/dismiss'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
