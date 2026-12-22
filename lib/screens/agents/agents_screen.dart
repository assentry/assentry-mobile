import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../ui/nav.dart';
import '../../ui/scroll_to_top.dart';
import '../../ui/sheets.dart';
import '../../ui/template/app_page.dart';
import '../../ui/toast.dart';
import '../../ui/widgets.dart';
import 'agent_screen.dart';

/// The website's Agents: connect an agent, and the agents list.
class AgentsScreen extends StatefulWidget {
  const AgentsScreen({super.key});
  @override
  State<AgentsScreen> createState() => _AgentsScreenState();
}

class _AgentsScreenState extends State<AgentsScreen> with ScrollToTop {
  @override
  int get tabIndex => Nav.agents;

  String _permissionCount(String agentId) {
    final n = (Store.instance.grants ?? const <Grant>[])
        .where((g) => g.agentId == agentId && g.active)
        .length;
    return n == 0
        ? 'no permissions'
        : (n == 1 ? '1 permission' : '$n permissions');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        final agents = Store.instance.agents;
        return AppPage(
          title: 'Your agents',
          subtitle: 'The AIs that act for you',
          controller: scroll,
          onRefresh: Store.instance.refreshDashboard,
          slivers: [
            Box(
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  GT.margin,
                  GT.gap,
                  GT.margin,
                  0,
                ),
                child: Button(
                  'Connect an agent',
                  icon: Icons.add_link_rounded,
                  expand: true,
                  onTap: () => ConnectSheet.show(context),
                ),
              ),
            ),
            if (agents == null)
              const Box(Skeleton(rows: 3))
            else
              Box(
                CardGroup(
                  title: 'Your agents',
                  intro: 'Open an agent to grant it permissions, see what it holds, or revoke it. Revoked agents can be deleted.',
                  children: [
                    if (agents.isEmpty)
                      const EmptyLine('No agents connected yet.'),
                    for (final a in agents)
                      RowTile(
                        leading: AgentTile(
                          platform: a.platform,
                          faded: !a.active,
                        ),
                        title: a.name,
                        titleColor: a.active ? null : GT.ink2,
                        subtitle:
                            '${a.platformLabel}${a.active ? ' · ${_permissionCount(a.id)}' : ' · revoked'}',
                        trailing: StatusChip(
                          a.active ? 'Active' : 'Revoked',
                          tone: a.active ? Tone.success : Tone.neutral,
                        ),
                        onTap: () => Nav.open(
                          context,
                          AgentScreen(agentId: a.id),
                          id: 'agent:${a.id}',
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

const _providers = ['claude', 'chatgpt', 'grok', 'other'];
const _providerLabels = {
  'claude': 'Claude',
  'chatgpt': 'ChatGPT',
  'grok': 'Grok',
  'other': 'Another AI',
};
const _settingsUrls = {
  'chatgpt': 'https://chatgpt.com/',
  'grok': 'https://grok.com/connectors',
};

String _claudeUrl(String mcp) =>
    'https://claude.ai/customize/connectors?modal=add-custom-connector&connectorName=Assentry&connectorUrl=${Uri.encodeComponent(mcp)}';

/// "Connect an agent": choose your AI, then connect. Each AI can be connected once
/// ("Another AI" covers many, so it's never taken).
abstract final class ConnectSheet {
  static Future<void> show(BuildContext context) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: GT.dark ? const Color(0xFF111111) : GT.page,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(GT.sheet)),
    ),
    builder: (_) => const _Connect(),
  );
}

class _Connect extends StatefulWidget {
  const _Connect();
  @override
  State<_Connect> createState() => _ConnectState();
}

class _ConnectState extends State<_Connect> {
  String? _chosen;
  bool _copied = false;

  Set<String> get _connected => {
    for (final a in Store.instance.agents ?? const <Agent>[])
      if (a.active && a.platform != 'other') a.platform,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.instance,
      builder: (context, _) {
        final connected = _connected;
        final provider =
            _chosen ??
            _providers.firstWhere(
              (p) => !connected.contains(p),
              orElse: () => 'other',
            );
        final label = _providerLabels[provider]!;
        final taken = connected.contains(provider);
        final oneTap = provider == 'claude';
        // A fixed height: choosing another AI only changes the actions at the bottom,
        // so nothing above them moves.
        final height = (MediaQuery.sizeOf(context).height * 0.85).clamp(
          0.0,
          640.0,
        );
        final explain = taken
            ? '$label is already connected. Each AI can be connected once; to connect it again, revoke it first.'
            : oneTap
            ? 'It opens Claude with everything filled in. Just review and confirm.'
            : 'Copy the address, then paste it into $label as a new connector.';
        return SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      10,
                      20,
                      20 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: GT.rule,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text('Connect an agent', style: T.title()),
                        const SizedBox(height: 4),
                        Text(
                          'Choose your AI, then connect it.',
                          style: T.secondary(),
                        ),
                        const SizedBox(height: 16),
                        for (final p in _providers) ...[
                          _ProviderRow(
                            platform: p,
                            label: _providerLabels[p]!,
                            selected: p == provider,
                            disabled: connected.contains(p),
                            onTap: () => setState(() {
                              _chosen = p;
                              _copied = false;
                            }),
                          ),
                          const SizedBox(height: 8),
                        ],
                        const Spacer(),
                        const SizedBox(height: 12),
                        Text(explain, style: T.secondary()),
                        const SizedBox(height: 12),
                        if (taken)
                          const Button(
                            'Already connected',
                            icon: Icons.check_rounded,
                            expand: true,
                            onTap: null,
                          )
                        else if (oneTap)
                          Button(
                            'Connect with Claude',
                            icon: Icons.open_in_new_rounded,
                            expand: true,
                            onTap: () {
                              launchUrl(
                                Uri.parse(_claudeUrl(Config.mcpUrl)),
                                mode: LaunchMode.externalApplication,
                              );
                              Navigator.of(context).pop();
                              Toast.show(
                                'Your agent shows up here once Claude connects.',
                              );
                            },
                          )
                        else ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: GT.dark
                                  ? const Color(0x0DFFFFFF)
                                  : GT.card,
                              borderRadius: BorderRadius.circular(GT.control),
                              border: Border.all(color: GT.cardBorder),
                            ),
                            child: SelectableText(
                              Config.mcpUrl,
                              style: T.body().copyWith(
                                fontFamily: 'Menlo',
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Button(
                                  _copied ? 'Copied' : 'Copy',
                                  icon: _copied
                                      ? Icons.check_rounded
                                      : Icons.copy_rounded,
                                  kind: ButtonKind.secondary,
                                  expand: true,
                                  onTap: () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: Config.mcpUrl),
                                    );
                                    Haptics.select();
                                    setState(() => _copied = true);
                                  },
                                ),
                              ),
                              if (_settingsUrls[provider] != null) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Button(
                                    'Open $label',
                                    icon: Icons.open_in_new_rounded,
                                    expand: true,
                                    onTap: () => launchUrl(
                                      Uri.parse(_settingsUrls[provider]!),
                                      mode: LaunchMode.externalApplication,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    required this.platform,
    required this.label,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });
  final String platform;
  final String label;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: disabled ? 0.45 : 1,
    child: Pressable(
      semantics: disabled ? '$label, already connected' : label,
      onTap: disabled
          ? null
          : () {
              Haptics.select();
              onTap();
            },
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: GT.dark ? const Color(0x0DFFFFFF) : GT.card,
          borderRadius: BorderRadius.circular(GT.control),
          border: Border.all(
            color: selected ? GT.brand : GT.cardBorder,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            AgentTile(platform: platform, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                disabled ? '$label (Already connected)' : label,
                style: T.rowTitle(),
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, color: GT.brand),
          ],
        ),
      ),
    ),
  );
}

/// Revoke, used on the list and the agent's page.
Future<bool> revokeAgent(BuildContext context, Agent a) async {
  final ok = await confirmAction(
    context,
    title: 'Revoke ${a.name}?',
    body: 'It is disconnected at once and its permissions end. To use it again, connect it again.',
    action: 'Revoke',
  );
  if (!ok) return false;
  try {
    await Api.instance.post('/agents/${a.id}/revoke');
    await Store.instance.refreshDashboard();
    Toast.show('${a.name} revoked');
    return true;
  } on ApiError catch (e) {
    Toast.show(e.message, error: true);
    return false;
  }
}
