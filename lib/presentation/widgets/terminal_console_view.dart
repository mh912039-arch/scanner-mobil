import 'package:flutter/material.dart';

import '../../domain/models/terminal_log_entry.dart';

/// Console monospace untuk memantau lalu lintas mentah TX/RX dengan adaptor ELM327 / ECU.
class TerminalConsoleView extends StatefulWidget {
  const TerminalConsoleView({
    super.key,
    required this.logs,
    required this.onClearLogs,
    this.isMaximized = false,
    this.onToggleMaximize,
  });

  final List<TerminalLogEntry> logs;
  final VoidCallback onClearLogs;
  final bool isMaximized;
  final VoidCallback? onToggleMaximize;

  @override
  State<TerminalConsoleView> createState() => _TerminalConsoleViewState();
}

class _TerminalConsoleViewState extends State<TerminalConsoleView> {
  final ScrollController _scrollController = ScrollController();
  bool _autoScroll = true;

  @override
  void didUpdateWidget(covariant TerminalConsoleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_autoScroll && widget.logs.length != oldWidget.logs.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF090D16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: const BoxDecoration(
              color: Color(0xFF111827),
              borderRadius: BorderRadius.vertical(top: Radius.circular(11)),
              border: Border(
                bottom: BorderSide(color: Color(0xFF1E293B)),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.terminal,
                  size: 16,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(width: 8),
                Text(
                  'Log Respons ECU (${widget.logs.length})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
                const Spacer(),
                FilterChip(
                  label: const Text(
                    'Auto-scroll',
                    style: TextStyle(fontSize: 11),
                  ),
                  selected: _autoScroll,
                  onSelected: (value) => setState(() => _autoScroll = value),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(width: 4),
                if (widget.onToggleMaximize != null)
                  IconButton(
                    tooltip: widget.isMaximized
                        ? 'Perkecil Terminal'
                        : 'Perbesar Terminal',
                    onPressed: widget.onToggleMaximize,
                    icon: Icon(
                      widget.isMaximized
                          ? Icons.close_fullscreen
                          : Icons.open_in_full,
                      size: 17,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                IconButton(
                  tooltip: 'Bersihkan Log',
                  onPressed: widget.logs.isEmpty ? null : widget.onClearLogs,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          Expanded(
            child: widget.logs.isEmpty
                ? const Center(
                    child: Text(
                      'Belum ada log komunikasi.',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(10),
                    itemCount: widget.logs.length,
                    itemBuilder: (context, index) {
                      final entry = widget.logs[index];
                      return _LogLineRow(entry: entry);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _LogLineRow extends StatelessWidget {
  const _LogLineRow({required this.entry});

  final TerminalLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final style = _styleForDirection(entry.direction);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.formattedTime,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 36,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: style.badgeBg,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              style.tag,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: style.textColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              entry.message,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: style.textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _DirectionVisual _styleForDirection(TerminalLogDirection direction) {
    switch (direction) {
      case TerminalLogDirection.tx:
        return const _DirectionVisual(
          tag: 'TX',
          textColor: Color(0xFF38BDF8),
          badgeBg: Color(0xFF0C2D48),
        );
      case TerminalLogDirection.rx:
        return const _DirectionVisual(
          tag: 'RX',
          textColor: Color(0xFF4ADE80),
          badgeBg: Color(0xFF0B2E1E),
        );
      case TerminalLogDirection.error:
        return const _DirectionVisual(
          tag: 'ERR',
          textColor: Color(0xFFF87171),
          badgeBg: Color(0xFF3B1219),
        );
      case TerminalLogDirection.system:
        return const _DirectionVisual(
          tag: 'SYS',
          textColor: Color(0xFFCBD5E1),
          badgeBg: Color(0xFF1E293B),
        );
    }
  }
}

class _DirectionVisual {
  const _DirectionVisual({
    required this.tag,
    required this.textColor,
    required this.badgeBg,
  });

  final String tag;
  final Color textColor;
  final Color badgeBg;
}
