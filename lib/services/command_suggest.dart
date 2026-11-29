import 'dart:convert';

import '../models/session_config.dart';

enum SuggestSource {
  /// 当前服务器：本次连接发送过的命令与服务器上的 shell 历史。
  server,
  quick,

  /// 本地记录的历史命令（不区分服务器）。
  local,
}

class CommandSuggestion {
  const CommandSuggestion(this.command, this.source, {this.label = ''});
  final String command;
  final SuggestSource source;

  /// 快捷命令的名称。
  final String label;
}

final _zshExtended = RegExp(r'^: \d+:\d+;');
final _bashTimestamp = RegExp(r'^#\d+$');

/// 本程序登录时注入的着色命令，在未开启 ignorespace 的服务器上会进入历史。
bool _isInjected(String cmd) =>
    cmd.contains('<<SSHR') || cmd.contains("alias ls='ls --color=auto'");

/// 解析 bash / zsh / fish 的历史文件内容，返回去重后的命令，最新在前。
List<String> parseShellHistory(String text, {int max = 2000}) {
  final lines = const LineSplitter().convert(text);
  final seen = <String>{};
  final out = <String>[];
  for (var i = lines.length - 1; i >= 0 && out.length < max; i--) {
    var l = lines[i];
    if (l.startsWith('- cmd: ')) {
      l = l.substring(7);
    } else if (l.startsWith('  ')) {
      continue; // fish 的 when / paths 字段
    }
    l = l.replaceFirst(_zshExtended, '').trim();
    if (l.isEmpty || _bashTimestamp.hasMatch(l) || _isInjected(l)) continue;
    if (seen.add(l)) out.add(l);
  }
  return out;
}

/// 按输入内容联想命令：以输入开头的排在包含输入的前面，同一档内按
/// 当前服务器、快捷命令、本地历史的顺序。
List<CommandSuggestion> suggestCommands(
  String input, {
  required List<String> server,
  required List<QuickCommand> quick,
  required List<String> local,
  int limit = 50,
}) {
  final raw = input.trim();
  final q = raw.toLowerCase();
  if (q.isEmpty) return const [];
  final seen = <String>{raw};
  final prefix = <CommandSuggestion>[];
  final contains = <CommandSuggestion>[];

  void add(String cmd, SuggestSource src, [String label = '']) {
    final lower = cmd.toLowerCase();
    final starts = lower.startsWith(q);
    if (!starts && !lower.contains(q) && !label.toLowerCase().contains(q)) return;
    if (_isInjected(cmd) || !seen.add(cmd)) return;
    (starts ? prefix : contains).add(CommandSuggestion(cmd, src, label: label));
  }

  for (final c in server) {
    add(c, SuggestSource.server);
  }
  for (final c in quick) {
    if (c.command.trim().isNotEmpty) add(c.command, SuggestSource.quick, c.name);
  }
  for (final c in local) {
    add(c, SuggestSource.local);
  }
  return [...prefix, ...contains].take(limit).toList();
}
